# SPARTA Studio for Linux

SPARTA DSMC를 CPU MPI 또는 NVIDIA GPU로 실행하고, 웹 브라우저에서 입력과 결과를 확인할 수 있는 비공식 오프라인 배포본입니다. Linux x86_64용 Podman 이미지에 SPARTA 27 Aug 2026, MPICH, Kokkos/CUDA, Studio 웹 앱과 Ar/N₂ 채널 예제를 담았습니다.

[**Linux 실행 패키지**](https://github.com/DaehyeonKyeong-berkeley/sparta-studio-podman/releases/download/v2026.12.28/SPARTA_Studio_Linux_public.tar.gz) · [**SHA-256 파일**](https://github.com/DaehyeonKyeong-berkeley/sparta-studio-podman/releases/download/v2026.12.28/SPARTA_Studio_Linux_public.tar.gz.sha256) · [전체 릴리스](https://github.com/DaehyeonKyeong-berkeley/sparta-studio-podman/releases/tag/v2026.12.28) · [한국어 사용 설명서](README_KO.md)

## 시작하기

위 실행 패키지와 SHA-256 파일을 같은 폴더에 넣고 계산 노드의 일반 계정에서 실행하세요. GitHub에서 자동으로 만드는 Source code ZIP에는 실행 이미지가 들어 있지 않습니다.

```bash
sha256sum -c SPARTA_Studio_Linux_public.tar.gz.sha256 &&
tar -xzf SPARTA_Studio_Linux_public.tar.gz &&
cd SPARTA &&
bash sparta.sh doctor &&
bash sparta.sh cpu 2
```

CPU 시험에서 `PASS | cpu | 100 steps`가 나오면 준비가 끝났습니다. 최초 실행 시 이미지의 체크섬과 ID를 대조하고 로컬 디스크에 등록합니다. 노드에서 추가 패키지를 내려받지 않습니다.

| 용도 | SPARTA 폴더에서 실행할 명령 |
|---|---|
| CPU 웹 서버 | `bash sparta.sh web cpu` |
| GPU 시험 | `bash sparta.sh gpu 0` |
| CPU와 GPU를 모두 선택할 수 있는 웹 서버 | `bash sparta.sh web gpu 0` |
| 예제 덱을 CPU 또는 GPU로 직접 실행 | `bash sparta.sh cpu 2 channel/in.sparta` 또는 `bash sparta.sh gpu 0 channel/in.sparta` |
| 웹 서버 상태 확인과 종료 | `bash sparta.sh status` · `bash sparta.sh stop` |

GPU 예시의 0은 할당된 장치의 물리 CDI 번호로 바꾸세요. 웹 서버는 한 번에 하나만 실행합니다. PC에서 터미널에 표시된 SSH 터널을 열고 `STUDIO READY` 아래의 일회용 주소를 브라우저에 붙여넣으세요. 주소는 다른 사람과 공유하지 마세요.

**Ar/N2 Planar Reservoir Channel**을 선택하고 **CPU · MPI Parallel** 또는 **GPU · Kokkos CUDA**를 지정한 뒤 **Calculate**를 누릅니다. 계산 결과는 기본적으로 `~/SPARTA-results/`에 저장됩니다.

![웹 화면에서 Ar/N₂ 예제의 GPU 계산을 100스텝 완료한 상태](studio-gpu.png)

## 지원 환경

- Linux x86_64와 rootless Podman, 노드 로컬 디스크가 필요합니다. 보조 UID/GID가 없는 단일 사용자 환경을 지원합니다.
- CPU는 단일 노드 MPI, GPU는 NVIDIA 한 장과 MPI 한 개로 실행합니다. GPU는 sm_86 또는 sm_89, 호환 호스트 드라이버와 NVIDIA CDI가 필요합니다.
- 웹에서 STEP, Studio 면 그룹 JSON과 SPARTA SURF 파일을 사용할 수 있습니다. 계산에는 신뢰할 수 있는 입력만 사용하세요.
- RHEL 8.10과 Podman 4.9.4-dev, A40은 목표 구성입니다. 실제 하드웨어와 SELinux 정책은 각 노드에서 확인하세요.

[검증 기록](VALIDATION.md) · [구성 요소별 고지와 소스](THIRD_PARTY.md) · [SPARTA 프로젝트](https://sparta.github.io/)

