# Component notices and source guide

SPARTA Studio for Linux is an unofficial application bundle. Rights in each component remain with its authors. Distributing the bundle together does not change individual licenses. No affiliation with the upstream developers, NVIDIA, a university or a hardware vendor is implied.

## SPARTA and Kokkos

The image includes the SPARTA 27 Aug 2026 source tree at `/opt/sparta/src`, including the GNU GPL version 2 text in `LICENSE`, build files under `cmake` and the bundled Kokkos source and license in `lib/kokkos`. The original source archive SHA-256 is `9f02e90d46c4ce44dca761d1ebe630d529d569829316b5875f4d2519ff38d1c0`. The pinned [upstream revision](https://github.com/sparta/sparta/tree/95b9abaa8bd548991cc3c3f1c58b34722f7ade74) is shared by both solvers. The source is also provided as a separate release asset. Retain its notices when redistributing.

The CPU executable uses the base C++ source files, the upstream style generator, C++17 and MPICH. The shipped MPI launcher is MPICH 5.0.2 gforker, installed as `mpirun`. See [MPICH source](https://github.com/pmodels/mpich) and its [runtime wheel](https://pypi.org/project/mpich/5.0.2/). The upstream source tree can be built in a writable directory using the following equivalent native build with an MPICH development installation.

```bash
cd src
bash Make.sh style
mpicxx -O2 -std=c++17 -DNDEBUG -DSPARTA_UNORDERED_MAP -DMPICH_SKIP_MPICXX ./*.cpp -o ../spa_mpi
```

The GPU target uses the Kokkos CUDA preset with MPI stubs and the Ampere 8.6 target. Build from the source root with the matching CUDA compiler, CMake and Ninja on a build machine.

```bash
cmake -S cmake -B build -G Ninja -C cmake/presets/kokkos_cuda.cmake \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_STANDARD=20 -DBUILD_SHARED_LIBS=OFF \
  -DBUILD_MPI=OFF -DPKG_MPI_STUBS=ON -DPKG_KOKKOS=ON \
  -DKokkos_ENABLE_CUDA=ON -DKokkos_ARCH_HOPPER90=OFF -DKokkos_ARCH_AMPERE86=ON
cmake --build build --target spa_kokkos_cuda
```

## Runtime components

- NVIDIA CUDA runtime library 12.6 is supplied in unmodified object form for use by this application under the [NVIDIA CUDA Toolkit agreement and supplement](https://docs.nvidia.com/cuda/archive/12.6.3/eula/index.html). Its license and restrictions apply separately. No rights to the NVIDIA SDK or runtime are granted under a free software license by this distribution. The user supplies a compatible host NVIDIA driver.
- The base is AlmaLinux 8.10. Package notices are located under `/usr/share/licenses`. See the [AlmaLinux 8.10 source packages](https://repo.almalinux.org/vault/8.10/) for corresponding sources.
- The image contains selected Python and shared runtime libraries. See `/opt/sparta/TOOLCHAIN.json` for the original build environment package identifiers, versions and hashes. This build inventory includes tools omitted from the runtime image. Python and installed module licenses are included under `/opt/sparta/toolchain/lib/python3.12` and `/opt/studio-pro/deps`. The [conda-forge feedstocks](https://github.com/conda-forge) provide source and build recipes.
- Web component and MPI notices are supplied in the release's `notices` directory. The browser loads the OCCT WebAssembly module separately from `/opt/studio-pro/frontend/dist/occt`, which contains its license files. The module can be replaced with a compatible build from the corresponding sources. Third-party license terms, including applicable modification and debugging rights, remain in effect.

The [notice index](notices/README.md) provides the matching upstream commits. The release includes the SPARTA source, the occt-import-js wrapper source and the Open CASCADE source. The Open CASCADE release archive omits the unrelated sample signing file `samples/xaml/uwp_TemporaryKey.pfx`. This explains its different digest from the upstream archive listed in the index. The [release checksums](SHA256SUMS) apply to the actual downloadable files.

