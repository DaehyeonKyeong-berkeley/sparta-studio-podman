#!/usr/bin/env bash
# SPARTA Studio for Linux x86-64 | one offline launcher for CPU, GPU and the GUI.
set +x
set -euo pipefail
umask 077
die() { printf 'SPARTA 오류 | %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }
usage() {
  cat <<'EOF'
bash sparta.sh                    Studio 자동 실행 (GPU 확인 후 CPU 또는 GPU)
bash sparta.sh web cpu            CPU 전용 화면
bash sparta.sh web gpu [번호]     GPU 필수, 화면에서 CPU 선택도 가능
bash sparta.sh remote [cpu|gpu] [번호]   브라우저 없이 로컬 전용 웹 서버
bash sparta.sh cpu [MPI 수] [입력 파일]   CPU 예제 시험 또는 내 입력 실행
bash sparta.sh gpu [번호] [입력 파일]     GPU 예제 시험 또는 내 입력 실행
bash sparta.sh check [번호]       컨테이너 안에서 실제 CUDA 연결 확인
bash sparta.sh doctor             설치 환경 확인
bash sparta.sh install            무결성 확인 및 설치만 수행
bash sparta.sh status | stop      내 웹 서버 확인 또는 종료
EOF
}
cmd=${1:-web}
mode=auto
param=''
force_remote=0
case $cmd in
  help|-h|--help) usage; exit 0;;
  doctor|install|status|stop) (( $# == 1 )) || die "bash sparta.sh $cmd";;
  check) (( $# <= 2 )) || die 'bash sparta.sh check [번호]'; mode=gpu; param=${2:-};;
  cpu|gpu) (( $# <= 3 )) || die 'bash sparta.sh cpu|gpu [MPI 수 또는 장치] [입력 파일]'; mode=$cmd; param=${2:-};;
  web|remote)
    if [[ $cmd == remote ]]; then force_remote=1; cmd=web; fi
    mode=${2:-auto}
    param=${3:-}
    if [[ $mode =~ ^([0-9]+|GPU-[0-9a-fA-F-]+)$ && $# == 2 ]]; then param=$mode; mode=gpu; fi
    [[ $mode == auto && $# -le 2 || $mode == cpu && $# -le 2 || $mode == gpu && $# -le 3 ]] || die 'bash sparta.sh web [cpu|gpu [번호]]';;
  *) usage; exit 2;;
esac

# Do not modify the login shell, system containers.conf or a shared home store.
(( EUID != 0 )) || die 'sudo 없이 일반 계정으로 실행하세요.'
[[ $(uname -sm) == 'Linux x86_64' ]] || die 'Linux x86_64 전용입니다.'
[[ -z ${CONTAINER_HOST:-} && -z ${CONTAINER_CONNECTION:-} ]] || die '원격 Podman 대신 배정받은 계산 노드에서 실행하세요.'
for tool in podman findmnt flock stat awk mktemp sed nproc od tr; do
  command -v "$tool" >/dev/null || die "$tool 명령이 필요합니다."
done
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
[[ -f $here/IMAGE_ID && ! -L $here/IMAGE_ID ]] || die '기존 설치의 IMAGE_ID 옆에 sparta.sh를 넣거나 처음 설치할 때 bash sparta.run을 실행하세요.'
expected=$(<"$here/IMAGE_ID")
case $expected in
  sha256:8d9b14fd61173c35a3657dc91499a855aa055f5766061ea35f7cd01f4936d5d0)
    image=localhost/sparta-studio:public-2026.12.28
    oci_sha=d30328b0c3e18158db78e63cfb6149fa397e3895f580bb59773d366c8a74690c
    legacy_manifest=db739f850a7f15de4848975c7bf82560441653ee687deb3f22a7cc9a5287164f;;
  sha256:a8a8d946b576c257f7dca5da2fc22893b76d78abd68094cab863467dd3f04473)
    image=localhost/sparta-studio:offline-2026.12
    oci_sha=4644351cb47d564c1a6e0715a260f3567bb57c43866ae4bbbabe4ba997ad9b8c
    legacy_manifest=0f0f2f2f5c6fe86f096681fe6959dc2695c1898bee3bbf7b2555e582b9e0800c;;
  *) die '지원하는 SPARTA Studio 반입본의 IMAGE_ID가 아닙니다.';;
esac
expected=${expected#sha256:}

sha_stream() {
  if command -v sha256sum >/dev/null; then sha256sum | awk '{print $1}'
  elif command -v shasum >/dev/null; then shasum -a 256 | awk '{print $1}'
  elif command -v openssl >/dev/null; then openssl dgst -sha256 | awk '{print $NF}'
  elif command -v python3 >/dev/null; then
    python3 -c 'import hashlib,sys
h=hashlib.sha256()
for b in iter(lambda:sys.stdin.buffer.read(1048576),b""):h.update(b)
print(h.hexdigest())'
  else die '체크섬 검증에는 sha256sum, shasum, openssl, python3 중 하나가 필요합니다.'
  fi
}

verify_bundle() (
  cd -- "$here"
  [[ -f SHA256SUMS && ! -L SHA256SUMS ]] || die 'SHA256SUMS 파일을 확인하세요.'
  local manifest hash file got seen_image=0 seen_launcher=0 seen_id=0
  manifest=$(sha_stream < SHA256SUMS)
  while read -r hash file || [[ -n $hash ]]; do
    [[ $hash =~ ^[0-9a-f]{64}$ && $file =~ ^[[:alnum:]_.-]+(/[[:alnum:]_.-]+)*$ && $file != *..* ]] || die 'SHA256SUMS 형식 오류'
    [[ -f $file && ! -L $file ]] || die "필요한 파일이 없습니다. $file"
    if [[ $file == sparta.sh ]]; then
      seen_launcher=1
      # A drop-in update changes only the launcher in these two pinned releases.
      if [[ $manifest == "$legacy_manifest" ]]; then
        say '기존 배포본 | 교체한 실행기를 제외한 원본 파일을 확인합니다.'
        continue
      fi
    fi
    [[ $file != IMAGE_ID ]] || seen_id=1
    if [[ $file == sparta.oci.tar ]]; then
      [[ $hash == "$oci_sha" ]] || die '예상한 이미지 체크섬과 일치하지 않습니다.'
      seen_image=1
    fi
    got=$(sha_stream < "$file")
    [[ $got == "$hash" ]] || die "파일 무결성 오류 | $file"
  done < SHA256SUMS
  (( seen_image && seen_launcher && seen_id )) || die 'SHA256SUMS에서 필수 항목이 누락됐습니다.'
)
name=sparta-studio-$UID
results=${SPARTA_RESULTS:-$HOME/SPARTA-results}
[[ $results == /* && $results != *:* && $results != *$'\n'* ]] || die 'SPARTA_RESULTS에는 콜론 없는 절대 경로를 사용하세요.'
network_fs() {
  case $1 in nfs*|cifs|smb*|lustre*|gpfs|beegfs|panfs|ceph*|fuse.*|9p|afs|glusterfs) return 0;; *) return 1;; esac
}
choose_scratch() {
  local candidate path fs opts
  local -a choices=(/var/tmp /tmp)
  if [[ -n ${SPARTA_SCRATCH:-} ]]; then choices=("$SPARTA_SCRATCH"); fi
  for candidate in "${choices[@]}"; do
    [[ -d $candidate && -w $candidate && -x $candidate ]] || continue
    path=$(cd -- "$candidate" && pwd -P) || continue
    [[ $path =~ ^/[A-Za-z0-9_./-]+$ ]] || continue
    fs=$(findmnt -T "$path" -no FSTYPE) || continue
    opts=$(findmnt -T "$path" -no OPTIONS) || continue
    network_fs "$fs" && continue
    [[ ,$opts, != *,noexec,* && ,$opts, != *,ro,* ]] || continue
    printf '%s' "$path"
    return
  done
  die '노드 로컬 저장소가 필요합니다. env SPARTA_SCRATCH=/로컬경로 bash sparta.sh'
}
scratch=$(choose_scratch)

private_dir() {
  if [[ ! -e $1 ]]; then mkdir -m 700 -- "$1" 2>/dev/null || [[ -d $1 ]] || die "$1 생성 실패"; fi
  [[ -d $1 && ! -L $1 && -O $1 && -w $1 && $(stat -c '%a' "$1") == 700 ]] || die "본인 소유 700 전용 디렉터리가 필요합니다. $1"
}
# Keep the node-local store independent of a network-mounted home directory.
local_dir=$scratch/sparta-studio-$UID
private_dir "$local_dir"
[[ ! -L $local_dir/install.lock && ! -L $local_dir/storage.conf ]] || die '저장소 설정에 심볼릭 링크가 있습니다.'
exec 9>>"$local_dir/install.lock"
flock 9
export CONTAINERS_STORAGE_CONF="$local_dir/storage.conf"
if [[ ! -e $CONTAINERS_STORAGE_CONF ]]; then
  conf=$(mktemp "$local_dir/storage.XXXXXXXX")
  cat >"$conf" <<EOF
[storage]
driver = "vfs"
graphroot = "$local_dir/storage"
rootless_storage_path = "$local_dir/storage"
runroot = "$local_dir/run"
[storage.options.vfs]
ignore_chown_errors = "true"
EOF
  mv -- "$conf" "$CONTAINERS_STORAGE_CONF"
fi
private_dir "$local_dir/tmp"
export TMPDIR="$local_dir/tmp"
info=$(podman info --format '{{.Store.GraphRoot}} {{.Store.GraphDriverName}} {{.Host.Security.Rootless}} {{.Host.OCIRuntime.Name}}') || die 'Podman rootless 초기화 실패. 이 노드의 사용자 네임스페이스와 XDG_RUNTIME_DIR을 확인하세요.'
[[ $info == "$local_dir/storage vfs true "* ]] || die "실제 Podman 저장소 또는 rootless 모드 불일치 | $info"
runtime=${info##* }
case $cmd in
  status) exec podman ps -a --filter "name=^$name$";;
  stop) exec podman stop -t 20 "$name";;
esac
maps=$(podman unshare cat /proc/self/uid_map /proc/self/gid_map)

browser=''
find_browser() {
  case ${SPARTA_BROWSER:-auto} in
    manual|none|remote) return 1;;
    auto) ;;
    *) die 'SPARTA_BROWSER는 auto, manual, remote 중 하나로 설정하세요.';;
  esac
  [[ -n ${DISPLAY:-} || -n ${WAYLAND_DISPLAY:-} || ${MOZ_HEADLESS:-} == 1 ]] || return 1
  local f version
  local -a choices=(/usr/bin/firefox /usr/bin/firefox-esr /opt/firefox/firefox "$(type -P firefox || :)" "$(type -P firefox-esr || :)")
  if [[ -n ${SPARTA_FIREFOX:-} ]]; then choices=("$SPARTA_FIREFOX"); fi
  for f in "${choices[@]}"; do
    [[ $f == /* && -x $f ]] || continue
    version=$("$f" --version 2>/dev/null) || continue
    [[ $version =~ Firefox[[:space:]]+([0-9]+) ]] && (( BASH_REMATCH[1] >= 102 )) || continue
    browser=$f
    printf 'Firefox | %s | %s\n' "$version" "$f"
    return 0
  done
  return 1
}

if [[ $cmd == doctor ]]; then
  hostname; uname -srmo; id; podman --version
  printf 'Podman | %s\nuid_map + gid_map\n%s\n' "$info" "$maps"
  findmnt -T "$local_dir/storage" -no TARGET,FSTYPE,OPTIONS
  df -h "$local_dir"
  printf '결과 폴더 | %s\n' "$results"
  if command -v getenforce >/dev/null; then printf 'SELinux | '; getenforce; fi
  if command -v nvidia-smi >/dev/null; then nvidia-smi -L || :; else say 'nvidia-smi 없음 | CPU 모드 가능'; fi
  say "GPU | ${SPARTA_GPU_MODE:-auto} | CUDA_VISIBLE_DEVICES=${CUDA_VISIBLE_DEVICES-unset} | SLURM_JOB_GPUS=${SLURM_JOB_GPUS-unset}"
  if ! find_browser; then say '자동 실행 가능한 화면 또는 Firefox 없음 | 수동 접속 안내 사용'; fi
  podman image inspect --format '{{.Id}}' "$image" 2>/dev/null || say '첫 실행 시 이미지를 로드합니다.'
  exit 0
fi
actual=$(podman image inspect --format '{{.Id}}' "$image" 2>/dev/null || true)
if [[ $cmd == install || ${actual#sha256:} != "$expected" ]]; then
  verify_bundle
  if [[ ${actual#sha256:} != "$expected" ]]; then
    printf '최초 오프라인 이미지 등록 | %s\n' "$local_dir/storage"
    podman load --input "$here/sparta.oci.tar" || die '이미지 등록 실패. 로컬 디스크 여유 공간과 권한을 확인하세요.'
    actual=$(podman image inspect --format '{{.Id}}' "$image" 2>/dev/null || true)
    if [[ ${actual#sha256:} != "$expected" ]]; then
      loaded=$(podman image inspect --format '{{.Id}}' "$expected" 2>/dev/null || true)
      [[ ${loaded#sha256:} == "$expected" ]] || die '등록한 OCI 이미지 ID가 일치하지 않습니다.'
      podman tag "$expected" "$image"
    fi
  fi
  printf 'IMAGE PASS | sha256:%s\n' "$expected"
fi
flock -u 9
exec 9>&-
[[ $cmd != install ]] || exit 0
# Always start the checked ID, even if a concurrent installation changes a tag.
image=$expected

limit=${SPARTA_CPU_LIMIT:-${SLURM_CPUS_PER_TASK:-128}}
[[ $limit =~ ^[1-9][0-9]{0,4}$ ]] || die 'SPARTA_CPU_LIMIT은 양의 정수입니다.'
(( limit <= 128 )) || limit=128
available=$(nproc)
(( limit <= available )) || limit=$available
flags=(--rm --pull=never --read-only --cap-drop=ALL --security-opt=no-new-privileges
       --tmpfs /tmp:rw,nosuid,nodev,mode=1777 --env STUDIO_ROOTLESS=1
       --env "STUDIO_CPU_LIMIT=$limit" --env "SPARTA_TIMEOUT_S=${SPARTA_TIMEOUT_S:-3600}"
       --env "SPARTA_FILE_LIMIT_BYTES=${SPARTA_FILE_LIMIT_BYTES:-536870912}")
if [[ $(awk '$3 > 1000 {n++} END {print n+0}' <<<"$maps") -ge 2 ]]; then
  flags+=(--userns=keep-id:uid=1000,gid=1000 --user 1000:1000)
else
  flags+=(--userns=keep-id:uid=0,gid=0 --user 0:0)
fi

# One physical GPU using the caller's existing device access. No CDI or privileged hook.
device_rw() {
  local dev=$1
  [[ -c $dev ]] || die "$dev 문자 장치가 없습니다. GPU를 배정받은 계산 노드인지 확인하고 관리자에게 해당 장치 노출을 요청하세요."
  [[ -r $dev && -w $dev ]] || die "$dev 읽기/쓰기 권한이 없습니다. 배정 및 장치 그룹 권한을 확인하세요."
  printf '  장치 %s\n' "$dev"
  flags+=(--device "$dev:$dev:rw")
}
driver_path() {
  local soname=$1 candidate resolved dir
  candidate=$(awk -v so="$soname" '$1 == so && /x86-64/ {print $NF;exit}' <<<"$ld_cache")
  for dir in "$candidate" "/usr/lib64/$soname" "/lib64/$soname" "/usr/lib64/nvidia/$soname" "/usr/lib/x86_64-linux-gnu/$soname" "/usr/lib/wsl/lib/$soname"; do
    [[ -n $dir && -f $dir && -r $dir ]] || continue
    resolved=$(readlink -f -- "$dir") || continue
    [[ $resolved == /* && $resolved != *:* && $resolved != */stubs/* && $resolved != */compat/* ]] || continue
    printf '%s' "$resolved"
    return 0
  done
  return 1
}
mount_lib() {
  local so=$1 path
  if ! path=$(driver_path "$so"); then
    [[ ${2:-} != required ]] || die "$so 호스트 NVIDIA 드라이버 라이브러리를 찾지 못했습니다. /sbin/ldconfig -p 결과를 확인하세요."
    return 0
  fi
  flags+=(--volume "$path:/usr/local/nvidia/lib64/$so:ro")
  printf '  드라이버 %s\n' "$so"
}
check_grant() {
  local var=$1 val=$2 item
  local -a list
  [[ $var != NVIDIA_VISIBLE_DEVICES || $val != all ]] || return 0
  IFS=, read -ra list <<<"$val"
  for item in "${list[@]}"; do
    if [[ $item == "$gpu_index" || $item == "$gpu_uuid" ]]; then return 0; fi
  done
  die "선택한 GPU와 $var 할당이 일치하지 않습니다. 물리 장치와 스케줄러의 번호 매핑을 확인하세요."
}
get_minor() {
  local xml minor info ident
  xml=$("$smi" -q -x -i "$gpu_uuid" 2>/dev/null) || xml=''
  minor=$(sed -nE 's/^[[:space:]]*<minor_number>([0-9]+)<\/minor_number>.*/\1/p' <<<"$xml")
  if [[ $minor =~ ^[0-9]+$ ]]; then printf '%s' "$minor"; return; fi
  for info in /proc/driver/nvidia/gpus/*/information; do
    [[ -r $info ]] || continue
    ident=$(awk '/^GPU UUID:/ {print $NF; exit}' "$info")
    [[ $ident == "$gpu_uuid" ]] || continue
    minor=$(awk '/^Device Minor:/ {print $NF; exit}' "$info")
    if [[ $minor =~ ^[0-9]+$ ]]; then printf '%s' "$minor"; return; fi
  done
  return 1
}
resolve_gpu() {
  local requested=$1 row desc
  [[ $requested =~ ^(0|[1-9][0-9]*|GPU-[0-9a-fA-F-]{36})$ ]] || die '배정된 GPU 번호 한 개를 지정하세요. 예) bash sparta.sh gpu 0'
  smi=$(type -P nvidia-smi) || die '호스트에서 nvidia-smi를 찾을 수 없습니다.'
  real_smi=$(readlink -f -- "$smi") || die 'nvidia-smi 경로 확인 실패'
  [[ -f $real_smi && -x $real_smi && $real_smi != *:* ]] || die 'nvidia-smi 실행 파일을 확인하세요.'
  row=$("$smi" -i "$requested" --query-gpu=index,uuid,driver_version,name --format=csv,noheader,nounits) || die 'nvidia-smi가 요청한 장치를 찾지 못했습니다. 배정된 실제 GPU 번호를 확인하세요.'
  [[ -n $row && $row != *$'\n'* ]] || die '한 장의 물리 GPU만 선택하세요.'
  IFS=, read -r gpu_index gpu_uuid driver desc <<<"$row"
  gpu_uuid=${gpu_uuid//[[:space:]]/}
  gpu_index=${gpu_index//[[:space:]]/}
  driver=${driver//[[:space:]]/}
  [[ $gpu_uuid =~ ^GPU-[0-9a-fA-F-]{36}$ && $gpu_index =~ ^[0-9]+$ ]] || die 'nvidia-smi가 반환한 장치 식별자를 확인할 수 없습니다.'
  [[ $requested == "$gpu_index" || $requested == "$gpu_uuid" ]] || die '지정한 GPU와 조회된 물리 장치가 일치하지 않습니다.'
  if [[ -n ${SLURM_STEP_GPUS+x} ]]; then check_grant SLURM_STEP_GPUS "$SLURM_STEP_GPUS"; fi
  if [[ -n ${SLURM_JOB_GPUS+x} ]]; then check_grant SLURM_JOB_GPUS "$SLURM_JOB_GPUS"; fi
  if [[ -n ${CUDA_VISIBLE_DEVICES+x} ]]; then check_grant CUDA_VISIBLE_DEVICES "$CUDA_VISIBLE_DEVICES"; fi
  if [[ -n ${NVIDIA_VISIBLE_DEVICES+x} ]]; then check_grant NVIDIA_VISIBLE_DEVICES "$NVIDIA_VISIBLE_DEVICES"; fi
  printf 'GPU %s | %s | NVIDIA %s\n' "$gpu_index" "${desc# }" "$driver"
}
direct_mounts() {
  local minor dev ld_cache='' ld so
  local -a wsl_drivers
  if [[ -c /dev/dxg && ! -c /dev/nvidiactl && $(uname -r) == *microsoft* ]]; then
    # WSL exposes a shared bridge. Only support local testing with one visible GPU.
    [[ $("$smi" --query-gpu=uuid --format=csv,noheader) == "$gpu_uuid" ]] || die 'WSL은 GPU 한 장 구성에서만 직접 연결을 지원합니다.'
    device_rw /dev/dxg
    wsl_drivers=(/usr/lib/wsl/drivers/nv_disp*.inf_amd64_*)
    [[ ${#wsl_drivers[@]} == 1 && -d ${wsl_drivers[0]} ]] || die 'WSL NVIDIA 드라이버 폴더가 하나로 확인되지 않습니다.'
    flags+=(--volume "/usr/lib/wsl/lib:/usr/lib/wsl/lib:ro" --volume "${wsl_drivers[0]}:${wsl_drivers[0]}:ro")
  else
    device_rw /dev/nvidiactl
    device_rw /dev/nvidia-uvm
    minor=$(get_minor) || die 'GPU의 실제 Device Minor를 확인하지 못했습니다. nvidia-smi -q의 Minor Number를 확인하세요.'
    dev=/dev/nvidia$minor
    device_rw "$dev"
    [[ $((16#$(stat -Lc %T -- "$dev"))) == "$minor" ]] || die "장치 번호와 $dev 정보가 일치하지 않습니다."
  fi
  for ld in /sbin/ldconfig /usr/sbin/ldconfig; do
    if [[ -x $ld ]]; then ld_cache=$("$ld" -p 2>/dev/null || true); break; fi
  done
  mount_lib libcuda.so.1 required
  mount_lib libnvidia-ml.so.1 required
  for so in libnvidia-ptxjitcompiler.so.1 libnvidia-nvvm.so.4 libnvidia-gpucomp.so.1 libnvidia-fatbinaryloader.so.1; do mount_lib "$so"; done
  if [[ $driver =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
    for so in libnvidia-ptxjitcompiler libnvidia-nvvm libnvidia-gpucomp libnvidia-fatbinaryloader; do mount_lib "$so.$driver"; done
  fi
  flags+=(--volume "$real_smi:/usr/local/bin/nvidia-smi:ro"
          --env "CUDA_VISIBLE_DEVICES=$gpu_uuid" --env NVIDIA_VISIBLE_DEVICES=void)
}

base_flags=("${flags[@]}")
gpu_backend=${SPARTA_GPU_MODE:-auto}
case $gpu_backend in auto|direct|cdi|hook) ;; *) die 'SPARTA_GPU_MODE는 auto, direct, cdi, hook 중 하나여야 합니다.';; esac

# Probe only a single assigned card. The probe has no user data mount or network.
pick_device() {
  local selected=${param:-${SPARTA_GPU:-}} grant multiple=0
  for grant in "${SLURM_STEP_GPUS-__unset__}" "${SLURM_JOB_GPUS-__unset__}" "${CUDA_VISIBLE_DEVICES-__unset__}" "${NVIDIA_VISIBLE_DEVICES-__unset__}"; do
    case $grant in
      ''|-1|NoDevFiles|none|void) die '이 작업에 배정된 GPU가 없습니다.';;
      __unset__|all) continue;;
      *,*) multiple=1; continue;;
    esac
    if [[ -z $selected ]]; then selected=$grant; fi
  done
  [[ -n $selected || $multiple == 0 ]] || die 'GPU가 여러 장 배정됐습니다. 실제 번호를 하나 지정하세요. 예) bash sparta.sh web gpu 0'
  if [[ -z $selected ]]; then
    selected=$(nvidia-smi --query-gpu=index --format=csv,noheader,nounits 2>/dev/null) || die 'NVIDIA 장치를 조회하지 못했습니다.'
  fi
  [[ $selected =~ ^(0|[1-9][0-9]*|GPU-[0-9a-fA-F-]{36})$ ]] ||
    die 'GPU 배정이 여러 장이거나 모호합니다. 배정받은 번호 한 개를 지정하세요. 예) bash sparta.sh web gpu 0'
  printf '%s' "$selected"
}
probe_device() (
  set -eu
  local request backend log ok=0
  local -a methods shared
  request=$(pick_device) || exit 1
  flags=()
  resolve_gpu "$request"
  if [[ $gpu_backend == auto ]]; then methods=(cdi direct); else methods=("$gpu_backend"); fi
  shared=()
  [[ $runtime != crun ]] || shared+=(--group-add keep-groups)
  for backend in "${methods[@]}"; do
    flags=("${shared[@]}")
    case $backend in
      cdi) flags+=(--unsetenv NVIDIA_VISIBLE_DEVICES --device "nvidia.com/gpu=$request");;
      direct) direct_mounts;;
      hook)
        [[ -d /usr/share/containers/oci/hooks.d ]] || die '사이트에서 구성한 NVIDIA hook이 필요합니다.'
        flags+=(--hooks-dir /usr/share/containers/oci/hooks.d --env "NVIDIA_VISIBLE_DEVICES=$request");;
    esac
    if log=$(podman run "${base_flags[@]}" "${flags[@]}" --network=none --env STUDIO_ACCEL=gpu \
       --entrypoint /opt/sparta/toolchain/bin/python "$image" -c \
       'import entry,os; entry.check_gpu(); assert os.access(os.environ["SPARTA_CUDA_SOLVER"], os.X_OK)' 2>&1); then
      printf 'GPU READY | %s | %s\n' "$backend" "$log"
      printf '%s\0' "${flags[@]}" > "$gpu_args" || exit 1
      ok=1
      break
    fi
    if [[ $gpu_backend == auto && $backend == cdi ]]; then
      say 'CDI 연결 불가 | 드라이버 직접 연결을 확인합니다.'
    else
      printf 'GPU 연결 실패 | %s | %s\n' "$backend" "$log" >&2
    fi
  done
  (( ok == 1 ))
)
if [[ $mode != cpu ]]; then
  gpu_args=$(mktemp "$local_dir/tmp/gpu-args.XXXXXXXX")
  if probe_device; then
    while IFS= read -r -d '' flag; do flags+=("$flag"); done < "$gpu_args"
    mode=gpu
  else
    rm -f -- "$gpu_args"
    if [[ $mode == gpu ]]; then die 'GPU 필수 모드입니다. CPU로 전환하지 않았습니다.'; fi
    say 'GPU를 사용할 수 없어 CPU 전용 Studio를 엽니다.'
    mode=cpu
  fi
  rm -f -- "$gpu_args"
fi
[[ $cmd != check ]] || exit 0
flags+=(--env "STUDIO_ACCEL=$mode")
ranks=1
if [[ $mode == cpu ]]; then
  flags+=(--env NVIDIA_VISIBLE_DEVICES=void)
  ranks=${param:-2}
  [[ -n $param || $limit != 1 ]] || ranks=1
  [[ $ranks =~ ^[1-9][0-9]{0,2}$ ]] && (( ranks <= limit )) || die "CPU MPI 개수는 1~$limit 범위에서 지정하세요."
fi

mkdir -p -- "$results"
results=$(cd -- "$results" && pwd -P)
[[ -O $results && -w $results && $results != / && $results != "$HOME" && $results != *:* ]] || die '본인이 소유한 결과 전용 경로를 지정하세요.'
if [[ $cmd == web ]]; then
  out=$results/web
  private_dir "$out"
  [[ ! -L $out/.web.lock ]] || die '웹 잠금 파일 경로에 심볼릭 링크가 있습니다.'
  exec 8>>"$out/.web.lock"
  flock -n 8 || die '이미 Studio가 열려 있습니다. 기존 창을 사용하세요. 재시작은 진행 중인 계산이 끝난 뒤 Ctrl+C로 종료하고 실행하세요.'
  # A compute node may be shared by many users. A fixed port is honored only on request.
  in_use() {
    local hex file
    printf -v hex '%04X' "$1"
    for file in /proc/net/tcp /proc/net/tcp6; do
      if [[ -r $file ]] && awk -v p=":$hex" '$2 ~ (p "$") && $4=="0A" {hit=1} END{exit !hit}' "$file"; then return 0; fi
    done
    return 1
  }
  port=${SPARTA_PORT:-51730}
  local_port=${SPARTA_LOCAL_PORT:-51732}
  for p in "$port" "$local_port"; do [[ $p =~ ^[1-9][0-9]{3,4}$ ]] && (( p>=1024 && p<=65535 )) || die '1024~65535 포트를 지정하세요.'; done
  if [[ -z ${SPARTA_PORT:-} ]]; then
    while in_use "$port"; do
      (( port < 51829 )) || die '사용 가능한 포트가 없습니다. SPARTA_PORT를 지정하세요.'
      port=$((port + 1))
    done
  elif in_use "$port"; then
    die "지정한 SPARTA_PORT=$port 포트가 사용 중입니다."
  fi
  if [[ ${SPARTA_BROWSER:-auto} == remote ]]; then force_remote=1; fi
  if [[ $force_remote == 0 ]]; then find_browser || :; fi
  STUDIO_TOKEN=$(od -vAn -N32 -tx1 /dev/urandom | tr -d ' \n')
  [[ $STUDIO_TOKEN =~ ^[a-f0-9]{64}$ ]] || die '일회용 로그인 주소 발급 실패'
  # Pass the secret only to podman. Avoid putting it in process arguments.
  flags+=(--name "$name" --env STUDIO_TOKEN --env "STUDIO_LOCAL_PORT=$port")
  case ${SPARTA_NETWORK:-private} in
    private) flags+=(--network=slirp4netns:port_handler=slirp4netns --publish "127.0.0.1:$port:51730");;
    host) flags+=(--network=host --env STUDIO_HOST_LOOPBACK=1 --env "STUDIO_PORT=$port");;
    *) die 'SPARTA_NETWORK는 private 또는 host를 사용하세요.';;
  esac
else
  flags+=(--network=none)
  if [[ $# == 3 ]]; then
    [[ -r $3 && -f $3 && ! -L $3 ]] || die '읽을 수 있는 일반 입력 파일을 지정하세요.'
    src=$(cd -- "$(dirname -- "$3")" && pwd -P)
    input=$(basename -- "$3")
    [[ $src != / && $src != "$HOME" && $src != "$here" && "$results/" != "$src/"* ]] || die '입력과 보조 파일만 들어 있는 별도 케이스 폴더를 사용하세요.'
    [[ -z $(find "$src" -mindepth 1 ! -type d ! -type f -print -quit) ]] || die '입력 폴더에 링크 또는 특수 파일이 있습니다.'
    out=$(mktemp -d "$results/${mode}-case.XXXXXXXX")
    mkdir "$out/work"
    cp -R -- "$src/." "$out/work/"
    chmod -R u+rwX -- "$out/work"
    action=(run "$ranks" "$input")
  else
    out=$(mktemp -d "$results/${mode}-check.XXXXXXXX")
    action=(test "$ranks")
  fi
fi
label=:Z
if network_fs "$(findmnt -T "$out" -no FSTYPE)"; then label=''; fi
flags+=(-v "$out:/data$label")
printf '결과 폴더 | %s\n' "$out"

if [[ $cmd != web ]]; then
  if podman run "${flags[@]}" "$image" "${action[@]}" 2>&1 | tee "$out/console.log"; then
    if [[ ${action[0]} == test ]]; then
      rid=$(awk -F= '/^RUN_ID=/{print $2}' "$out/console.log")
      [[ $rid =~ ^[A-Za-z0-9_-]+$ ]] || die '시험 결과 ID 없음'
      for f in "$out/runs/$rid/record.json" "$out/runs/$rid/work/"{log.sparta,grid.dump}; do
        [[ -s $f && -O $f ]] || die "결과 또는 호스트 소유권 오류 | $f"
      done
      echo "PASS | $mode | 100 steps | $out/runs/$rid/work"
    else
      echo "계산 프로세스 정상 종료 | $out/work"
    fi
  else
    rc=$?
    echo "실행 실패($rc) | $out/console.log" >&2
    if [[ $mode == gpu ]]; then echo 'GPU 할당, NVIDIA 드라이버, 장치 접근 권한 및 SELinux 정책을 확인하세요.' >&2; fi
    exit "$rc"
  fi
  exit 0
fi

# The image's gate remains responsible for validating the token, cookie, Host and Origin.
# Notice successful UI requests. A bookmarked, already used URL may be reopened
# if and only if the same browser still has an authenticated cookie.
watch_app=$(cat <<'PY'
import entry
real_gate = entry.protected
def observe(app, token):
    shown = set()
    async def observed(scope, receive, send):
        path = scope.get("path")
        if scope["type"] == "http" and scope["method"] == "GET" and path in ("/", "/api/health") and path not in shown:
            shown.add(path)
            print("STUDIO AUTH OK" if path == "/" else "STUDIO UI OK", flush=True)
        return await app(scope, receive, send)
    gate = real_gate(observed, token)
    async def serve(scope, receive, send):
        if scope["type"] != "http" or scope.get("method") != "GET" or scope.get("path") != "/":
            return await gate(scope,receive,send)
        denied = False
        async def intercept(event):
            nonlocal denied
            if event["type"] == "http.response.start" and event["status"] == 403:
                denied = True
            if not denied:
                await send(event)
        await gate(scope,receive,intercept)
        if denied and scope.get("query_string") and "cookie" in {k.decode("ascii", "ignore") for k, _ in scope["headers"]}:
            denied = False
            await gate(dict(scope,query_string=b""),receive,intercept)
        if denied:
            from starlette.responses import PlainTextResponse
            q = scope.get("query_string") or b""
            if q and len(q)!=70:
                msg = "로그인 주소가 잘렸거나 다른 문자가 포함됐습니다. 터미널의 주소 전체를 사용하세요."
            elif q:
                msg = "이미 사용했거나 현재 실행과 다른 로그인 주소입니다. 로그인한 창에서 / 를 열거나 실행 터미널에서 새 주소를 발급하세요."
            else:
                msg = "터미널에서 실행한 Studio 전용 창을 사용하세요. 이 브라우저에는 유효한 로그인 쿠키가 없습니다."
            return await PlainTextResponse("Studio login required\n"+msg,403,headers={"Cache-Control":"no-store","Referrer-Policy":"no-referrer"})(scope,receive,send)
    return serve
entry.protected = observe
entry.main()
PY
)
url="http://127.0.0.1:$port"
printf 'Studio | %s | %s | %s\n' "$(hostname)" "$mode" "$url"
say '사용 중 이 터미널을 유지하세요. 계산 완료 후 Ctrl+C로 종료합니다.'
print_link() {
  local key=${1#*token=}
  say '일회용 주소는 한 번만 사용하고 다른 사람에게 공유하지 마세요.'
  if [[ $force_remote == 0 ]]; then
    printf '이 계산 노드의 최신 브라우저에서 열기\n%s/?token=%s\n' "$url" "$key"
  fi
  if [[ $force_remote == 1 || -z ${DISPLAY:-} && -z ${WAYLAND_DISPLAY:-} || ${SPARTA_BROWSER:-auto} != manual ]]; then
    printf '다른 호스트에서 열려면 그 호스트에서 아래 SSH 명령을 실행하고 창을 유지하세요.\n'
    printf 'ssh -N -L 127.0.0.1:%s:127.0.0.1:%s %s@%s\n' "$local_port" "$port" "$(id -un)" "$(hostname -f 2>/dev/null || hostname)"
    printf 'SSH 연결 후 브라우저 주소\nhttp://127.0.0.1:%s/?token=%s\n' "$local_port" "$key"
  fi
}

start_browser() (
  set -eu
  unset STUDIO_TOKEN CONTAINERS_STORAGE_CONF
  exec 8>&-
  local dir startup target
  dir=$(mktemp -d "$local_dir/ff.XXXXXXXX") || die 'Firefox 임시 폴더 생성 실패'
  [[ $dir == "$local_dir"/ff.???????? && -O $dir && -d $dir && ! -L $dir ]] || exit 1
  cleanup_profile() {
    if [[ -d $dir && ! -L $dir && -O $dir && $dir == "$local_dir"/ff.???????? ]]; then
      rm -rf -- "$dir"
    fi
  }
  trap 'if [[ -d $state && ! -f $state/ok ]]; then : >"$state/failed"; fi; cleanup_profile' EXIT
  mkdir -m 700 -- "$dir/profile"
  target=$1
  startup="$dir/profile/user.js"
  cat >"$startup" <<EOF
user_pref("browser.startup.homepage", "$target");
user_pref("browser.startup.page", 1);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("startup.homepage_welcome_url", "");
user_pref("startup.homepage_welcome_url.additional", "");
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.firstrunSkipsHomepage", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.sessionstore.resume_from_crash", false);
EOF
  unset target
  set --
  # Use only a profile path in argv. This avoids exposing the one-time URL to ps.
  "$browser" --no-remote --profile "$dir/profile" </dev/null >/dev/null 2>&1 || :
  printf 'Firefox가 닫혔습니다. 계산이 끝나면 이 터미널에서 Ctrl+C로 Studio를 종료하세요.\n'
)

relay() {
  local line started=0 i state
  state=$(mktemp -d "$local_dir/tmp/ui.XXXXXXXX") || die '임시 디렉터리 생성 실패'
  unset STUDIO_TOKEN
  while IFS= read -r line; do
    case $line in
      http://127.0.0.1:*'/?token='*)
        if [[ $started != 0 || $line != "$url/?token="* || ! ${line#*token=} =~ ^[a-f0-9]{64}$ ]]; then
          printf 'Studio 로그인 주소를 확인하지 못했습니다.\n' >&2
          continue
        fi
        started=1
        if [[ -n $browser ]]; then
          printf 'Firefox | 별도 프로필로 자동 로그인 중\n'
          start_browser "$line" </dev/null &
          (
            exec 8>&-
            for ((i=0; i<120; ++i)); do
              [[ -d $state && ! -e $state/ok ]] || exit 0
              [[ ! -e $state/failed ]] || break
              sleep 1
            done
            if [[ -d $state && ! -e $state/ok ]]; then
              say 'Firefox가 자동으로 연결되지 않았습니다. 아래 주소로 접속할 수 있습니다.'
              print_link "$line"
            fi
          ) </dev/null &
        else
          print_link "$line"
        fi
        line=''
        ;;
      'STUDIO AUTH OK') : >"$state/ok"; say 'LOGIN OK | 브라우저 인증 완료';;
      'STUDIO UI OK') say 'STUDIO UI OK | 화면에서 API 요청 확인';;
      *token=*) :;;
      *) printf '%s\n' "$line";;
    esac
  done
  rm -f -- "$state/ok" "$state/failed"
  rmdir -- "$state" || :
}
# No credential is passed on the command line. The UI is loopback-only.
STUDIO_TOKEN=$STUDIO_TOKEN podman run "${flags[@]}" --entrypoint /opt/sparta/toolchain/bin/python "$image" -c "$watch_app" web | relay
