# SPARTA Studio for Linux

SPARTA DSMC의 CPU MPI와 NVIDIA GPU Kokkos/CUDA를 오프라인에서 실행하는 비공식 배포본입니다. 웹 GUI, STEP 변환 모듈과 Ar/N₂ 예제가 포함됩니다.

## Linux에서 한 파일로 실행하기

**[sparta.run 다운로드 · 303 MB](https://github.com/DaehyeonKyeong-berkeley/sparta-studio-podman/releases/download/v2026.12.28.1/sparta.run)**

처음 설치한다면 이 파일 하나를 작업 폴더로 가져오세요. Linux x86_64 계산 노드에서 일반 계정으로 실행합니다.

```bash
bash sparta.run
```

처음에는 이미지 검증과 설치를 진행합니다. 다음부터도 같은 명령입니다. GPU 연결을 확인하고 Studio를 연 뒤, 같은 노드에서 사용 가능한 Firefox가 있으면 전용 창으로 자동 로그인합니다. 터미널은 계산이 끝날 때까지 열어 두세요.

## 2026.12.28 설치본을 계속 쓰려면

**[sparta.sh 업데이트 · 31 KB](https://github.com/DaehyeonKyeong-berkeley/sparta-studio-podman/releases/download/v2026.12.28.1/sparta.sh)** 하나로 기존 설치 폴더의 `sparta.sh`를 교체합니다. 계산 중이면 먼저 작업을 끝내고 기존 Studio를 종료하세요.

```bash
bash sparta.sh
```

기존 `go.sh`나 `gpu.sh`를 따로 실행할 필요가 없습니다. 새 설치 파일에도 동일한 `sparta.sh`가 들어 있습니다. 소스 아카이브와 SHA-256 목록은 설치에 필요하지 않습니다.

## 환경에 따른 동작

- GPU를 한 장으로 특정할 수 있으면 CDI 연결을 확인하고, 필요할 때 노드의 NVIDIA 드라이버와 배정 장치를 직접 연결합니다. GPU를 사용할 수 없으면 기본 웹 실행은 CPU 전용으로 열립니다.
- GPU가 꼭 필요할 때는 `bash sparta.run web gpu 0`으로 실행합니다. 0은 배정받은 실제 GPU 번호로 바꿉니다. GPU를 지정한 작업은 CPU로 바뀌지 않습니다.
- Firefox는 102 이상을 찾습니다. 화면이 없는 노드는 SSH 연결 방법과 로그인 주소를 안내합니다. 서버를 자동으로 외부에 공개하지 않습니다.
- 결과는 기본적으로 `~/SPARTA-results/`에 저장됩니다. 새 설치에서는 CPU, GPU, 상태 확인, 종료 모두 `bash sparta.run` 뒤에 원하는 명령을 추가합니다.

| 작업 | 명령 |
|---|---|
| CPU 2 MPI로 100스텝 시험 | `bash sparta.run cpu 2` |
| 배정받은 GPU 한 장으로 100스텝 시험 | `bash sparta.run gpu` |
| CPU 전용 화면 | `bash sparta.run web cpu` |
| 브라우저가 없는 노드 | `bash sparta.run remote` |
| 환경 점검 | `bash sparta.run doctor` |
| 상태 확인, 종료 | `bash sparta.run status`, `bash sparta.run stop` |

Linux x86_64와 rootless Podman 및 노드 로컬 저장소가 필요합니다. 기존 GPU 솔버는 NVIDIA sm_86과 sm_89에 한정됩니다.

[한국어 설명서](README_KO.md) · [검증 기록](VALIDATION.md) · [배포 파일 체크섬](SHA256SUMS) · [소스와 고지](THIRD_PARTY.md) · [릴리스](https://github.com/DaehyeonKyeong-berkeley/sparta-studio-podman/releases/tag/v2026.12.28.1)

![Ar/N₂ 채널 예제의 GPU 계산 완료 화면](studio-gpu.png)
