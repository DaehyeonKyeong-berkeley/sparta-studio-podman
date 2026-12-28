#!/usr/bin/env bash
set -euo pipefail
umask 077
die() { printf 'SPARTA 오류 | %s\n' "$*" >&2; exit 1; }
usage() {
cat <<'EOF'
  bash sparta.sh doctor                 노드 환경 확인
  bash sparta.sh install                무결성 확인 및 오프라인 로드
  bash sparta.sh cpu [MPI수] [입력파일]   기본 2 MPI, 입력 생략 시 Ar/N2 검증
  bash sparta.sh gpu [장치] [입력파일]    할당받은 CDI 번호 또는 GPU-UUID 한 개
  bash sparta.sh web cpu                CPU 웹 GUI
  bash sparta.sh web gpu [장치]          CPU와 GPU 선택 가능한 웹 GUI
  bash sparta.sh status | stop          이 노드의 내 GUI 조회 또는 종료
EOF
}
cmd=${1:-help}
case $cmd in
  help|-h|--help) usage; exit 0;;
  doctor|install|status|stop) (( $# == 1 )) || die "bash sparta.sh $cmd";;
  cpu|gpu) (( $# <= 3 )) || die 'bash sparta.sh cpu|gpu [MPI수 또는 장치] [입력파일]';;
  web) [[ ${2:-cpu} == cpu && $# -le 2 || ${2:-} == gpu && $# -le 3 ]] || die 'bash sparta.sh web cpu 또는 bash sparta.sh web gpu 장치';;
  *) usage; exit 2;;
esac
(( EUID != 0 )) || die 'sudo 없이 일반 계정으로 실행하세요.'
[[ $(uname -sm) == 'Linux x86_64' ]] || die 'Linux x86_64 전용입니다.'
[[ -z ${CONTAINER_HOST:-} && -z ${CONTAINER_CONNECTION:-} ]] || die '원격 Podman 설정을 해제하고 실제 계산 노드에서 실행하세요.'
for tool in podman findmnt flock sha256sum stat awk mktemp; do
  command -v "$tool" >/dev/null || die "$tool 명령이 필요합니다."
done
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
image=localhost/sparta-studio:public-2026.12.28
name=sparta-studio-$UID
scratch=${SPARTA_SCRATCH:-/var/tmp}
results=${SPARTA_RESULTS:-$HOME/SPARTA-results}
[[ $results == /* && $results != *:* && $results != *$'\n'* ]] || die 'SPARTA_RESULTS에는 콜론 없는 절대 경로를 사용하세요.'
[[ -d $scratch && -x $scratch && -w $scratch ]] || die '사용할 수 있는 로컬 SPARTA_SCRATCH 경로를 지정하세요.'
scratch=$(cd -- "$scratch" && pwd -P)
[[ $scratch =~ ^/[A-Za-z0-9_./-]+$ ]] || die 'SPARTA_SCRATCH는 공백 없는 영문 절대 경로가 필요합니다.'
network_fs() {
  case "$1" in nfs*|cifs|smb*|lustre*|gpfs|beegfs|panfs|ceph*|fuse.*|9p|afs|glusterfs) return 0;; *) return 1;; esac
}
fstype=$(findmnt -T "$scratch" -no FSTYPE)
opts=$(findmnt -T "$scratch" -no OPTIONS)
network_fs "$fstype" && die "이미지 저장소가 $fstype 입니다. SPARTA_SCRATCH를 로컬 XFS 등으로 지정하세요."
[[ ,$opts, != *,noexec,* && ,$opts, != *,ro,* ]] || die "로컬 저장소의 쓰기 및 실행 권한을 확인하세요. $scratch"
private_dir() {
  if [[ ! -e $1 ]]; then mkdir -m 700 -- "$1" 2>/dev/null || [[ -d $1 ]] || die "$1 생성 실패"; fi
  [[ -d $1 && ! -L $1 && -O $1 && -w $1 && $(stat -c '%a' "$1") == 700 ]] || die "본인 소유 700 전용 디렉터리가 필요합니다. $1"
}
# Keep the node-local store independent of a network-mounted home directory.
local_dir=$scratch/sparta-studio-$UID
private_dir "$local_dir"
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
if [[ $cmd == doctor ]]; then
  hostname; uname -srmo; id; podman --version
  printf 'GraphRoot / driver / rootless / runtime\n%s\nuid_map + gid_map\n%s\n' "$info" "$maps"
  findmnt -T "$local_dir/storage" -no TARGET,FSTYPE,OPTIONS
  df -h "$local_dir"
  if [[ -d $results ]]; then findmnt -T "$results" -no TARGET,FSTYPE,OPTIONS; fi
  printf 'Results %s\n' "$results"
  if command -v getenforce >/dev/null; then getenforce; fi
  if command -v nvidia-smi >/dev/null; then nvidia-smi -L || true; else echo 'nvidia-smi 없음. CPU 사용 가능'; fi
  if command -v nvidia-ctk >/dev/null; then nvidia-ctk cdi list || true; else echo 'nvidia-ctk 없음. CDI는 관리자 설정 확인'; fi
  echo "CUDA_VISIBLE_DEVICES=${CUDA_VISIBLE_DEVICES-unset}  SLURM_JOB_GPUS=${SLURM_JOB_GPUS-unset}"
  podman image inspect --format '{{.Id}}' "$image" 2>/dev/null || echo '첫 실행 시 이미지를 로드합니다.'
  exit 0
fi
expected=$(<"$here/IMAGE_ID")
expected=${expected#sha256:}
[[ $expected =~ ^[a-f0-9]{64}$ ]] || die 'IMAGE_ID 파일 오류'
actual=$(podman image inspect --format '{{.Id}}' "$image" 2>/dev/null || true)
if [[ $cmd == install || ${actual#sha256:} != "$expected" ]]; then
  (cd -- "$here" && sha256sum --check SHA256SUMS) || die '반입본 무결성 검사 실패'
  if [[ ${actual#sha256:} != "$expected" ]]; then
    echo "초기 로드 중 | $local_dir/storage"
    podman load --input "$here/sparta.oci.tar" || die '이미지 로드 실패. doctor 결과와 최초 쓰기 오류, 디스크 여유를 확인하세요.'
    actual=$(podman image inspect --format '{{.Id}}' "$image" 2>/dev/null || true)
    if [[ ${actual#sha256:} != "$expected" ]]; then
      loaded=$(podman image inspect --format '{{.Id}}' "$expected" 2>/dev/null || true)
      [[ ${loaded#sha256:} == "$expected" ]] || die '일치하는 OCI 이미지가 없습니다.'
      podman tag "$expected" "$image"
      actual=$(podman image inspect --format '{{.Id}}' "$image")
    fi
    [[ ${actual#sha256:} == "$expected" ]] || die "이미지 ID 불일치 | $actual"
  fi
  printf 'IMAGE PASS %s sha256:%s\n' "$image" "$expected"
fi
flock -u 9
exec 9>&-
[[ $cmd != install ]] || exit 0

mode=$cmd
param=${2:-}
if [[ $cmd == web ]]; then mode=${2:-cpu}; param=${3:-}; fi
limit=${SPARTA_CPU_LIMIT:-${SLURM_CPUS_PER_TASK:-128}}
[[ $limit =~ ^[1-9][0-9]{0,4}$ ]] || die 'SPARTA_CPU_LIMIT은 양의 정수입니다.'
(( limit <= 128 )) || limit=128
available=$(nproc)
(( limit <= available )) || limit=$available
flags=(--rm --pull=never --read-only --cap-drop=ALL --security-opt=no-new-privileges
       --tmpfs /tmp:rw,nosuid,nodev,mode=1777 --env STUDIO_ROOTLESS=1 --env "STUDIO_ACCEL=$mode"
       --env "STUDIO_CPU_LIMIT=$limit" --env "SPARTA_TIMEOUT_S=${SPARTA_TIMEOUT_S:-3600}"
       --env "SPARTA_FILE_LIMIT_BYTES=${SPARTA_FILE_LIMIT_BYTES:-536870912}")
if [[ $(awk '$3 > 1000 {n++} END {print n+0}' <<<"$maps") -ge 2 ]]; then
  flags+=(--userns=keep-id:uid=1000,gid=1000 --user 1000:1000)
else
  flags+=(--userns=keep-id:uid=0,gid=0 --user 0:0)
fi
if [[ $mode == cpu ]]; then
  ranks=${param:-2}
  [[ -n $param || $limit != 1 ]] || ranks=1
  [[ $ranks =~ ^[1-9][0-9]{0,2}$ ]] && (( ranks <= limit )) || die "CPU MPI 개수는 1~$limit 범위에서 지정하세요."
  flags+=(--env NVIDIA_VISIBLE_DEVICES=void)
else
  ranks=1
  gpu=${param:-${SPARTA_GPU:-}}
  if [[ -z $gpu && -z ${SLURM_JOB_ID:-} && -z ${PBS_JOBID:-} && -z ${LSB_JOBID:-} && -z ${CUDA_VISIBLE_DEVICES+x} ]] && command -v nvidia-smi >/dev/null; then
    if [[ $(nvidia-smi --query-gpu=index --format=csv,noheader 2>/dev/null) == 0 ]]; then gpu=0; fi
  fi
  [[ $gpu =~ ^([0-9]+|GPU-[0-9a-fA-F-]+)$ ]] || die '배정된 GPU 하나를 명시하세요. 예) bash sparta.sh gpu 0 (CDI의 실제 번호 또는 GPU-UUID)'
  case ${CUDA_VISIBLE_DEVICES-unset} in ""|-1|NoDevFiles) die '현재 세션에 GPU가 할당되지 않았습니다.';; esac
  if [[ -n ${SLURM_STEP_GPUS:-${SLURM_JOB_GPUS:-}} ]]; then
    granted=${SLURM_STEP_GPUS:-${SLURM_JOB_GPUS:-}}
    [[ ,$granted, == *",$gpu,"* ]] || die "Slurm 할당 GPU($granted)와 요청($gpu)이 다릅니다. 할당된 실제 장치 이름을 사용하세요."
  fi
  if [[ -z ${SLURM_STEP_GPUS:-} && -n ${CUDA_VISIBLE_DEVICES:-} ]]; then
    [[ ,$CUDA_VISIBLE_DEVICES, == *",$gpu,"* ]] || die 'CUDA_VISIBLE_DEVICES와 장치가 일치하지 않습니다. 실제 장치 번호와 스케줄러 매핑을 확인하세요.'
  fi
  [[ $runtime != crun ]] || flags+=(--group-add keep-groups)
  case ${SPARTA_GPU_MODE:-cdi} in
    cdi) flags+=(--unsetenv NVIDIA_VISIBLE_DEVICES --device "nvidia.com/gpu=$gpu");;
    hook) [[ -d /usr/share/containers/oci/hooks.d ]] || die '사이트의 NVIDIA OCI hook 설정이 필요합니다.'
          flags+=(--hooks-dir /usr/share/containers/oci/hooks.d --env "NVIDIA_VISIBLE_DEVICES=$gpu");;
    *) die 'SPARTA_GPU_MODE는 cdi 또는 hook을 사용하세요.';;
  esac
fi
mkdir -p -- "$results"
results=$(cd -- "$results" && pwd -P)
[[ -O $results && -w $results && $results != / && $results != "$HOME" && $results != *:* ]] || die '본인이 소유한 결과 전용 경로를 지정하세요.'
if [[ $cmd == web ]]; then
  out=$results/web
  private_dir "$out"
  [[ ! -L $out/.web.lock ]] || die '웹 잠금 파일 경로에 심볼릭 링크가 있습니다.'
  exec 8>>"$out/.web.lock"
  flock -n 8 || die '다른 GUI가 같은 결과 폴더를 쓰고 있습니다. 다른 SPARTA_RESULTS를 지정하세요.'
  port=${SPARTA_PORT:-51730}
  local_port=${SPARTA_LOCAL_PORT:-51732}
  for p in "$port" "$local_port"; do [[ $p =~ ^[1-9][0-9]{3,4}$ ]] && (( p>=1024 && p<=65535 )) || die '1024~65535 포트를 지정하세요.'; done
  STUDIO_TOKEN=$(od -vAn -N32 -tx1 /dev/urandom | tr -d ' \n')
  export STUDIO_TOKEN
  flags+=(--name "$name" --env STUDIO_TOKEN --env "STUDIO_LOCAL_PORT=$local_port")
  case ${SPARTA_NETWORK:-private} in
    private) flags+=(--network=slirp4netns:port_handler=slirp4netns --publish "127.0.0.1:$port:51730");;
    host) flags+=(--network=host --env STUDIO_HOST_LOOPBACK=1 --env "STUDIO_PORT=$port");;
    *) die 'SPARTA_NETWORK는 private 또는 host를 사용하세요.';;
  esac
  printf '내 PC의 터미널에서 아래 SSH 터널을 열고, 준비가 끝나면 표시되는 일회용 주소를 브라우저에 붙여넣으세요.\nssh -N -L 127.0.0.1:%s:127.0.0.1:%s %s@%s\n' "$local_port" "$port" "$(id -un)" "$(hostname -f 2>/dev/null || hostname)"
  printf '종료는 Ctrl+C 또는 다른 터미널에서 bash sparta.sh stop\n'
  action=(web)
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
if [[ $cmd == web ]]; then
  exec podman run "${flags[@]}" "$image" web
fi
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
  if [[ $mode == gpu ]]; then echo 'GPU 할당, NVIDIA 드라이버, CDI, 장치 접근 권한 및 SELinux 정책을 확인하세요.' >&2; fi
  exit "$rc"
fi
