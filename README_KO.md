# SPARTA Studio · Linux 통합 실행기

Linux x86_64 계산 노드에서 CPU MPI와 NVIDIA GPU Kokkos/CUDA를 실행합니다. Studio 웹 화면과 Ar/N₂ 채널 예제, STEP 변환 모듈이 들어 있습니다. 이 버전은 공개 배포본의 솔버와 이미지를 그대로 사용합니다.

## 처음 설치할 때

**`sparta.run` 하나**를 쓰기 가능한 폴더로 반입합니다. 배정받은 계산 노드의 일반 사용자 터미널에서 실행합니다.

```bash
bash sparta.run
```

첫 실행은 파일 내부의 SHA-256을 검증하고 같은 위치에 `SPARTA-2026.12.28.1` 폴더를 만듭니다. 디스크에 로컬 Podman 이미지를 등록한 뒤 Studio를 엽니다. 다음에도 같은 명령을 쓰면 됩니다. 오프라인 서버에서 추가 다운로드, 빌드, sudo가 필요 없습니다. 새 노드에 옮길 때도 `sparta.run` 하나면 됩니다. 바이너리를 포함하므로 텍스트 편집기에서 저장하거나 줄바꿈을 변환하지 마세요.

## 기존 설치를 업데이트할 때

2026.12.28 공개판 또는 기존 2026.12 오프라인판이 있으면 **`sparta.sh` 한 파일**로 업데이트할 수 있습니다. 작업 중인 계산을 끝내고 Studio를 종료한 뒤 `IMAGE_ID`가 있는 설치 폴더의 기존 `sparta.sh`를 교체하세요.

```bash
bash sparta.sh
```

`go.sh`와 `gpu.sh`를 추가로 받을 필요가 없습니다. 원래 실행기와 현재 실행기의 해시가 다르므로 이전 버전에서 `sha256sum -c SHA256SUMS`를 직접 실행하면 교체한 실행기 항목은 실패합니다. 통합 실행기의 `install`은 기존 두 버전의 원본 목록을 식별해 이미지와 나머지 파일을 대조합니다. 실행기 자체는 이번 배포의 별도 SHA-256을 사용합니다. 이미 로드한 이미지의 ID가 일치하면 재사용합니다.

## 정상 실행 확인

- 첫 설치에서는 `IMAGE PASS`가 나옵니다. GPU가 할당되면 먼저 컨테이너 내부에서 CUDA를 초기화한 뒤 `GPU READY`를 표시합니다. CDI를 쓸 수 없으면 배정된 장치 하나와 드라이버를 직접 연결해 다시 확인합니다. `nvidia-ctk`가 없어도 이 경로를 시도합니다.
- 기본 웹 실행에서 GPU를 사용할 수 없거나 할당이 여러 장이라 선택이 모호하면 이유를 출력하고 CPU 화면을 엽니다. GPU를 직접 지정한 웹 실행과 GPU 계산은 오류를 표시하고 중단합니다. 계산을 시작한 뒤 다른 장치로 바꿔 재실행하지 않습니다.
- `STUDIO READY | GPU` 또는 `STUDIO READY | CPU`는 서버가 준비됐다는 뜻입니다. 화면이 있는 노드에서는 Firefox 102 이상을 탐색하고 `/usr/bin/firefox`를 우선합니다. 실행 중인 일반 브라우저와 별도의 임시 프로필로 자동 로그인합니다. `LOGIN OK`는 세션 인증, `STUDIO UI OK`는 웹 화면에서 인증된 API 요청을 보냈다는 뜻입니다.
- **Ar/N2 Planar Reservoir Channel**을 열고 **CPU · MPI Parallel** 또는 **GPU · Kokkos CUDA**를 지정한 뒤 **Calculate**를 누릅니다. **Results**에서 결과를 확인하세요. High-Speed Replay는 이전 결과의 재생입니다.
- 사용 중 터미널을 열어 두세요. 계산 종료 후 Studio 터미널에서 Ctrl+C로 닫습니다. 브라우저 창을 닫아도 계산 서버는 계속 동작합니다. 같은 결과 폴더를 쓰는 Studio는 동시에 두 개를 시작할 수 없습니다.

## 실행 명령

설치 폴더의 `bash sparta.sh`와 상위 폴더의 `bash sparta.run`은 같은 인수를 받습니다.

| 할 일 | 설치 폴더에서 |
|---|---|
| 자동 실행 | `bash sparta.sh` |
| CPU 전용 웹 | `bash sparta.sh web cpu` |
| GPU 필수 웹 | `bash sparta.sh web gpu 0` |
| CPU 2 MPI 예제 | `bash sparta.sh cpu 2` |
| GPU 예제 | `bash sparta.sh gpu 0` |
| 실제 GPU 연결 확인 | `bash sparta.sh check` |
| 내 입력 실행 | `bash sparta.sh gpu 0 channel/in.sparta` |
| CPU로 내 입력 실행 | `bash sparta.sh cpu 2 channel/in.sparta` |
| 브라우저 없이 웹 시작 | `bash sparta.sh remote` |
| 환경 확인, 이미지 검증 및 등록 | `bash sparta.sh doctor` 또는 `bash sparta.sh install` |
| 웹 상태 확인, 종료 | `bash sparta.sh status` 또는 `bash sparta.sh stop` |

예시의 0은 배정받은 실제 장치 번호 또는 GPU UUID로 바꿉니다. 명시한 GPU가 스케줄러의 장치 목록과 다르면 작업을 중단합니다. 기본 예제는 100스텝과 64셀의 출력 파일을 확인합니다. 내 입력은 전용 폴더에 필요한 보조 파일을 함께 두세요. 실행기는 폴더 전체를 새 결과 디렉터리로 복사합니다. 원본 예제를 수정하기 전에 별도 복사하세요.

## 화면이 없는 서버

브라우저나 디스플레이가 없을 때 터미널에 접속 방법이 나옵니다. 다른 호스트의 브라우저를 사용하려면 그 호스트의 터미널에서 안내된 SSH 명령을 실행한 뒤 **SSH 연결 후 브라우저 주소**를 열어야 합니다. 로그인 노드 경유가 필요하면 사이트가 허용한 SSH 경로를 사용하세요. 일회용 주소와 실행 로그는 공유하지 마세요. 이미 인증한 브라우저에서는 토큰 없이 같은 주소의 `/`로 돌아갈 수 있습니다. 세션을 잃었다면 계산 완료 후 서버를 재시작하세요.

- 기본 서버 포트 51730이 사용 중이면 51829까지 빈 포트를 찾습니다. SSH 터널의 브라우저 쪽 기본 포트는 51732입니다. `SPARTA_PORT`, `SPARTA_LOCAL_PORT`로 각각 지정할 수 있습니다. 지정한 포트가 사용 중이면 다른 프로세스를 중단하지 않고 안내합니다.
- 다른 경로의 Firefox는 `env SPARTA_FIREFOX=/경로/firefox bash sparta.sh`로 지정합니다. `env SPARTA_BROWSER=manual bash sparta.sh`는 직접 열 수 있는 주소를 표시합니다.
- 웹은 기본적으로 slirp4netns와 127.0.0.1만 사용합니다. 호스트 네트워크 공유를 허용하는 사이트에 한해 `env SPARTA_NETWORK=host bash sparta.sh`를 사용할 수 있습니다. 이때도 수신 주소는 127.0.0.1입니다. CLI 계산과 GPU 연결 시험은 컨테이너 네트워크를 끕니다.

## 환경과 결과

- Linux x86_64, Bash, 일반 리눅스 명령, rootless Podman과 실행 가능한 로컬 디스크가 필요합니다. 압축 해제에 tar와 gzip, 검증에 sha256sum, shasum, openssl, python3 중 하나가 필요합니다. 네트워크 홈의 기존 Podman 설정은 변경하지 않습니다. 보조 ID가 없는 계정은 단일 ID 매핑과 VFS를 사용합니다.
- 이미지와 임시 파일은 기본적으로 `/var/tmp/sparta-studio-$UID/`에 둡니다. 사용할 수 없으면 `/tmp`를 검사합니다. 직접 지정하려면 기존 로컬 경로를 `SPARTA_SCRATCH`로 설정하세요. 로컬 VFS는 수 GB의 여유 공간이 필요합니다.
- 계산 결과는 `~/SPARTA-results/`에 남습니다. 웹은 `web/runs/<ID>/work/`, CLI는 실행마다 다른 하위 폴더에 기록합니다. `SPARTA_RESULTS`에 본인 소유의 영속 경로를 지정할 수 있습니다. 로컬 전용 결과 폴더만 SELinux 재레이블 대상으로 지정합니다.
- 단일 노드 MPI와 NVIDIA GPU 한 장을 지원합니다. 현재 GPU 바이너리와 런타임 검사는 sm_86 또는 sm_89에 한정됩니다. 호환 드라이버와 장치 사용 권한이 필요합니다. 직접 연결, CDI, 사이트 설정 hook 중 하나만 강제하려면 `SPARTA_GPU_MODE=direct`, `cdi`, `hook` 중 하나를 env 명령에 지정합니다.
- 자원 할당에 따라 `SPARTA_CPU_LIMIT`을 설정할 수 있습니다. 웹 기본 시간 제한은 3600초, 파일당 512 MiB이며 `SPARTA_TIMEOUT_S`와 `SPARTA_FILE_LIMIT_BYTES`로 조절합니다. CLI 입력 덱에는 이 웹 제한이 적용되지 않습니다.
- 구성 요소별 고지와 소스 정보는 THIRD_PARTY.md와 notices 폴더에 있습니다.
