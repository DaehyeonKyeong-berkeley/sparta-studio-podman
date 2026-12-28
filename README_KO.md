# SPARTA Studio Pro · Linux 반입본

SPARTA 27 Aug 2026의 CPU MPI와 NVIDIA Kokkos/CUDA 솔버, 기존 웹 GUI, CAD 변환 모듈과 Ar/N₂ 채널 예제가 한 이미지에 들어 있습니다. 대상은 RHEL 8.10 x86_64 계산 노드와 rootless Podman 4.9.4-dev입니다. 노드에서 인터넷 접속, pip 설치, 소스 빌드 또는 sudo가 필요하지 않습니다.

## 1. 처음 한 번

반입 파일은 `SPARTA_Studio_Linux_public.tar.gz`와 `SPARTA_Studio_Linux_public.tar.gz.sha256`입니다. 두 파일을 같은 빈 작업 폴더에 두고, **배정받은 계산 노드의 일반 계정**으로 실행하세요. 홈 또는 공유 폴더에서 압축을 풀 수 있습니다. 작업 할당과 GPU 접근은 스케줄러 정책을 따릅니다.

```bash
sha256sum -c SPARTA_Studio_Linux_public.tar.gz.sha256 &&
tar -xzf SPARTA_Studio_Linux_public.tar.gz &&
cd SPARTA
bash sparta.sh doctor
bash sparta.sh cpu 2
```

마지막 줄은 최초 이미지 등록과 검증을 같이 합니다. CPU 1개만 배정되면 `bash sparta.sh cpu 1`을 사용하세요. 계산 없이 등록만 할 때는 `bash sparta.sh install`을 씁니다. CPU 노드에서 GPU가 없어도 CPU를 사용할 수 있습니다.

| 확인 메시지 | 의미 |
|---|---|
| `IMAGE PASS` | 초기 등록 또는 install에서 압축 내부 체크섬과 OCI 이미지 ID 일치 |
| `PASS \| cpu \| 100 steps` | CPU MPI 작업, 64셀 결과, 호스트 소유권 확인 |
| `PASS \| gpu \| 100 steps` | 실제 CUDA 장치, Kokkos GPU 로그, 64셀 결과, 호스트 소유권 확인 |
| `STUDIO READY` | 웹 서버 기동 완료. 바로 아래에 표시된 1회용 주소 사용 |

## 2. CPU와 GPU를 각각 시험

GPU 노드에서는 먼저 `bash sparta.sh doctor`로 장치와 할당 정보를 봅니다. 아래의 **0은 배정받은 실제 NVIDIA CDI 장치 번호**로 바꾸세요. 하나의 GPU만 연결합니다. GPU 시험이 실패하면 CPU로 자동 전환하지 않습니다.

```bash
bash sparta.sh cpu 2
bash sparta.sh gpu 0
```

두 명령은 같은 Ar 70% · N₂ 30% 채널의 300 K, 0.4 Pa / 0.2 Pa 입력을 사용합니다. DSMC의 난수 처리와 병렬 분할에 따라 최종 입자 수는 달라집니다. 짧은 예제는 솔버 작동과 출력 검증용입니다. 공정 물리 모델의 수렴과 실험 일치 여부는 별도로 확인해야 합니다.

- CPU는 단일 노드 MPICH gforker입니다. 실행 가능 CPU 수와 `SLURM_CPUS_PER_TASK`를 참고합니다. 할당량이 더 작으면 예를 들어 `export SPARTA_CPU_LIMIT=4`로 맞춥니다. 명령행은 최대 128, GUI는 최대 56 MPI입니다. 여러 노드에 걸친 MPI는 구성하지 않았습니다.
- GPU는 A40용 sm_86 바이너리와 CUDA 12.6 런타임을 포함합니다. sm_86 또는 sm_89 장치 한 장, MPI 한 개로 실행합니다. 나머지 GPU 아키텍처는 현재 반입본의 검사에서 중단됩니다. 호스트에 호환되는 NVIDIA 드라이버, 장치 권한과 CDI 구성이 필요합니다. 스케줄러가 표시 번호를 다시 매긴다면 할당된 물리 장치와 CDI 매핑부터 확인하세요.
- 기본은 NVIDIA CDI입니다. 관리자가 NVIDIA OCI hook 방식을 구성한 서버에서만 `SPARTA_GPU_MODE=hook bash sparta.sh gpu 0`처럼 실행합니다. hook은 현장 확인이 필요합니다.

## 3. 기존 웹 GUI 접속

같은 결과 폴더에서는 아래 명령 중 하나만 실행합니다. GPU 노드에서는 GPU 웹을 띄우면 화면에서 CPU 계산도 선택할 수 있습니다.

```bash
bash sparta.sh web gpu 0
```

CPU만 쓸 경우 다음을 실행합니다.

```bash
bash sparta.sh web cpu
```

1. 서버 터미널을 유지합니다. **내 PC의 새 터미널**에서 실행기가 출력한 SSH 명령을 실행합니다. 계정과 노드 이름은 PC에서 실제로 연결할 수 있는 값으로 맞춥니다. 기본 예시는 `ssh -N -L 127.0.0.1:51732:127.0.0.1:51730 USER@COMPUTE_NODE`입니다. 로그인 노드를 거치는 사이트는 허용된 경로에 맞춰 `ssh -J USER@LOGIN_NODE -N -L 127.0.0.1:51732:127.0.0.1:51730 USER@COMPUTE_NODE`를 씁니다.
2. `STUDIO READY` 아래의 **전체 주소**를 같은 PC의 브라우저에 붙여넣습니다. 주소는 한 번만 사용 가능하며 접속 후 세션 쿠키로 인증합니다. 연결 주소와 서버 터미널 로그를 공유하지 마세요. 로그인한 브라우저에서 새로고침은 가능합니다. 세션을 잃었다면 진행 중인 계산이 없는지 확인한 뒤 GUI를 재시작합니다.
3. 상단에서 **Ar/N2 Planar Reservoir Channel**을 선택하고 **CPU · MPI Parallel** 및 MPI 개수, 또는 **GPU · Kokkos CUDA**를 선택한 뒤 **Calculate**를 누릅니다. **Results**에서 결과를 확인합니다. High-Speed Replay는 기존 기록 재생입니다. Auto / Replay는 실행 환경에 따라 계산 방식이 바뀝니다.
4. 종료 전 계산 완료를 확인합니다. 서버에서 Ctrl+C 또는 같은 노드의 다른 셸에서 `bash sparta.sh stop`을 사용합니다. 상태는 `bash sparta.sh status`입니다. 서버를 종료하면 진행 중인 계산도 중단됩니다.

기본은 slirp4netns 포트 포워딩이며 외부 공개 주소를 바인딩하지 않습니다. 포트가 사용 중이면 `SPARTA_PORT=51740 SPARTA_LOCAL_PORT=51742 bash sparta.sh web cpu`로 바꿉니다. slirp4netns를 쓸 수 없고 정책에서 호스트 네트워크 공유를 허용한 경우에만 `SPARTA_NETWORK=host bash sparta.sh web cpu`를 사용합니다. 이때도 웹은 127.0.0.1에서만 수신합니다. CLI 계산의 네트워크는 비활성화됩니다.

## 4. 내 입력으로 계산

수정할 예제는 새 폴더에 복사하세요. 원본 channel은 반입본 체크섬에 포함됩니다.

```bash
cp -R channel "$HOME/ArN2-test"
bash sparta.sh cpu 2 "$HOME/ArN2-test/in.sparta"
bash sparta.sh gpu 0 "$HOME/ArN2-test/in.sparta"
```

CLI는 입력 파일이 있는 **폴더 전체**를 매번 고유한 결과 디렉터리로 복사하고 그 복사본에서 실행합니다. 본인이 신뢰하는 덱과 필요한 보조 파일만 전용 폴더에 두세요. 보조 파일은 상대 경로로 참조합니다. 심볼릭 링크, 외부 절대 경로, 컨테이너 밖의 파일, 여러 노드를 요구하는 덱은 지원 대상에서 제외합니다. GPU 미지원 명령은 CPU 모드로 별도 검토하세요.

## 5. 보관 위치와 운영

| 구분 | 기본 위치 |
|---|---|
| 반입본 | 압축을 푼 SPARTA 폴더. 다음 노드의 이미지 로드용으로 보관 |
| 이미지, 임시 파일 | 노드 로컬 `/var/tmp/sparta-studio-$UID/` 내부 전용 VFS 저장소 |
| CPU·GPU 검증 | `~/SPARTA-results/{cpu,gpu}-check.*/runs/<ID>/work/` |
| 내 입력 계산 | `~/SPARTA-results/{cpu,gpu}-case.*/work/` 및 상위 console.log |
| 웹 계산 | `~/SPARTA-results/web/runs/<ID>/record.json`과 같은 폴더의 `work/` |

기본 홈이 영속 저장소인지 확인하세요. 결과 경로를 바꾸려면 **첫 실행 전** 본인이 소유한 전용 경로를 `export SPARTA_RESULTS=/project/내계정/SPARTA-results`로 지정합니다. 같은 결과를 이어서 보려면 다음 셸에서도 동일하게 지정합니다. 임시 디스크에 결과를 놓았다면 할당 종료나 정리 전에 폴더를 영속 작업 공간으로 복사하세요.

실행기는 로컬 파일시스템과 실행 권한을 확인하고 실제 GraphRoot, vfs, rootless 및 사용자 매핑을 검사합니다. 보조 UID/GID가 없는 경우 호스트 일반 계정과 컨테이너 0을 연결하고 Linux capabilities를 제거합니다. 기존 홈의 Podman 설정과 저장소는 그대로 둡니다. 이미지는 `localhost/sparta-studio:public-2026.12.28`로 등록하고 매번 IMAGE_ID를 확인한 뒤 `--pull=never`로 실행합니다.

기본 저장소를 사용할 수 없으면 `export SPARTA_SCRATCH=/노드로컬경로`에 쓰기·실행 가능한 로컬 경로를 지정합니다. 영문 경로를 사용하고 첫 실행 전에 수 GB의 여유 공간을 확인하세요. VFS는 실행 중 추가 복사 공간이 필요합니다. 노드가 바뀌거나 로컬 저장소가 정리되면 첫 호출에서 다시 로드됩니다. 동일 계정·노드·SPARTA_SCRATCH 조합을 유지하세요.

웹 계산의 기본 시간 제한은 3,600초이며 출력 파일당 512 MiB입니다. 할당 범위에 맞춰 시작 전에 `SPARTA_TIMEOUT_S`와 `SPARTA_FILE_LIMIT_BYTES`를 지정할 수 있습니다. 직접 덱을 실행하는 CLI는 웹 워커 제한을 사용하지 않습니다.

## 6. 오류를 좁히는 순서

- `no subuid ranges found`가 나와도 단일 매핑으로 계속 진행할 수 있습니다. 마지막 PASS와 종료 코드를 확인합니다. `lsetxattr`, `lchown`, `insufficient UIDs`로 중단되면 doctor의 실제 GraphRoot와 로컬 마운트, UID/GID 맵을 확인하세요.
- GPU의 `unresolvable CDI devices`는 호스트에서 해당 CDI 이름이 등록되어 있는지 확인하세요. `nvidia-smi -L`, 가능한 경우 `nvidia-ctk cdi list` 결과와 배정 번호를 대조합니다. CUDA 오류가 나면 호스트 드라이버, 할당, 그룹, SELinux 장치 정책을 확인합니다.
- 결과 쓰기 거부 시 본인 소유 전용 폴더를 사용하세요. 로컬 결과 하위 폴더에는 :Z가 적용됩니다. 네트워크 저장소에는 재레이블을 요청하지 않습니다. SELinux enforcing 환경은 해당 경로와 장치에 대한 사이트 허용 정책이 필요합니다. 보안 정책을 해제하는 명령은 포함하지 않았습니다.
- 웹 포트 오류는 계산 노드와 SSH 목적지 일치 여부, slirp4netns 및 포트 충돌을 확인합니다. 경로 길이 오류는 사이트가 제공하는 짧은 XDG_RUNTIME_DIR 사용 여부를 확인하세요. 인증 전 일반 주소의 HTTP 403은 정상입니다.
- 개발 환경에서 사용한 하드웨어는 RTX 4060 Ti입니다. RHEL 8.10, Podman 4.9.4-dev, 실제 A40과 SELinux enforcing은 대상 노드에서 확인하세요. Linux의 웹 CAD 가져오기는 STEP, Studio 면 그룹 JSON, SPARTA SURF를 사용합니다.
- SPARTA와 Kokkos 소스는 OCI 이미지의 /opt/sparta/src에 들어 있습니다. 구성 요소별 고지와 관련 소스 안내는 THIRD_PARTY.md와 notices 폴더를 참고하세요.

[Podman 사용자 매핑](https://docs.podman.io/en/v4.9.3/markdown/podman-run.1.html#userns-mode) · [NVIDIA CDI](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/cdi-support.html)
