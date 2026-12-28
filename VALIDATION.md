# Linux 공개본 실행 확인

2026-12-28에 릴리스용 압축파일을 빈 디렉터리에 풀어 시험했습니다. 이는 짧은 계산으로 설치·입출력·웹 연결을 확인한 기록입니다. 물리 모델의 정확도나 생산 계산의 수렴을 보증하지 않습니다.

| 항목 | 시험 조건 |
|---|---|
| 실행 파일 | `SPARTA_Studio_Linux_public.tar.gz`, 303,352,938 bytes |
| SHA-256 | `ae4ac2065d84a0469ca9154345ab0c3a256d99a76ec251edc6b1386f3c4b9621` |
| 이미지 | `localhost/sparta-studio:public-2026.12.28` |
| OCI ID | `sha256:8d9b14fd61173c35a3657dc91499a855aa055f5766061ea35f7cd01f4936d5d0` |
| Linux | Ubuntu 26.04, WSL2 6.6.114.1, x86_64 |
| Podman | 4.9.3, rootless, crun, 로컬 ext4 VFS, cgroups 비활성, SELinux 비활성 |
| 사용자 | 보조 ID가 없는 시험 네임스페이스, UID와 GID 모두 컨테이너 0 → 호스트 1000, 길이 1 |
| GPU | RTX 4060 Ti, sm_89, 시험용 WSL CDI 장치 1개 |
| 예제 | Ar/N₂, 300 K, 양단 0.4 Pa와 0.2 Pa, 16 × 4 셀, 100스텝 |

## 확인 결과

- 외부 SHA-256과 내부 파일별 체크섬을 확인하고, 로드된 태그 및 이미지 ID를 대조했습니다. 각 실행은 별도 Bash에서 `--pull=never`로 진행했습니다.
- CPU 2 MPI와 GPU 1 MPI 시험이 모두 끝났습니다. 최종 압력장 64셀, 로그와 격자 출력, 일반 계정의 파일 소유권을 확인했습니다.
- Chromium에서 CPU 웹과 GPU 웹을 각각 열고 상단 Calculate 버튼으로 두 모드의 작업을 완료했습니다. GPU 웹에서 CPU 작업도 확인했습니다. 브라우저 요청과 WebSocket 수신, CAD WASM 로드, GUI 상태 확인과 종료를 시험했습니다.
- 인증 전 API와 재사용한 일회용 주소, 외부 Origin 요청은 403을 반환했습니다. 노드의 시험 포트는 127.0.0.1에서만 수신했습니다.
- `channel/in.sparta`를 CLI 입력으로 지정해 두 솔버에서 별도 실행했습니다.

목표 환경의 RHEL 8.10, Podman 4.9.4-dev, A40, SELinux enforcing, 실제 클러스터 할당과 SSH 터널은 이 로컬 시험에 포함되지 않았습니다.

