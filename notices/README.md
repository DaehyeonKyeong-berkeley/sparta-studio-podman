# Component licenses and source access

[THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt) preserves the original license texts. Files with identical content share a heading. [package-sources.json](package-sources.json) lists the components, versions, source or distribution links, and SHA-256 checksums. Search the text file for a package name or the checksum of a notice to find its terms.

The index covers the web application, the Vite build tool, the Python packages installed with Studio, SPARTA, Kokkos and MPICH. The toolchain section records all 73 packages in the original build environment. The runtime image includes a subset of those components. Package checksums match the build inventory. SQLite's package metadata uses the identifier `blessing` and links to the [SQLite copyright statement](https://www.sqlite.org/copyright.html).

## Browser CAD reader

The STEP reader uses **occt-import-js 0.0.23** and **Open CASCADE Technology 7.6.1**. The notices include the GNU Lesser General Public License version 2.1 texts supplied with both components and the Open CASCADE exception version 1.0.

| Component | Pinned source | SHA-256 of the upstream source archive used for verification |
| --- | --- | --- |
| occt-import-js | [kovacsv/occt-import-js at c2148e54](https://github.com/kovacsv/occt-import-js/tree/c2148e54b456b571238d35cac037d304053d64b2) | `2bd3799b2ac56cbf3f0df6300a51c8890e137bd001462702b356f621e33ff192` |
| Open CASCADE Technology | [Open-Cascade-SAS/OCCT at d2abb6d8](https://github.com/Open-Cascade-SAS/OCCT/tree/d2abb6d844231cb8f29be6894440874a4700e4a5) | `2715d89a1bc44dfd34dab88f729c445ea93f6b57d6539b0c89614a80ae144a6c` |

The distributed JavaScript loader and WebAssembly module match the files in the pinned occt-import-js `dist` directory byte for byte. Their individual checksums are in the index. To build a compatible replacement, place the pinned OCCT source tree in the wrapper's `occt` directory and follow the [upstream CMake and Emscripten instructions](https://github.com/kovacsv/occt-import-js/blob/c2148e54b456b571238d35cac037d304053d64b2/README.md). In a writable copy of the web distribution, replace the loader in `assets/occt-import-js-*.js` and the module in `occt/occt-import-js.wasm` together. Preserve the filenames referenced by the application.

## Solver and runtime

- The [SPARTA source revision](https://github.com/sparta/sparta/tree/95b9abaa8bd548991cc3c3f1c58b34722f7ade74) includes [Kokkos](https://github.com/sparta/sparta/tree/95b9abaa8bd548991cc3c3f1c58b34722f7ade74/lib/kokkos). The image includes the solver source tree and the upstream license files.
- The [MPICH 5.0.2 wheel](https://pypi.org/project/mpich/5.0.2/) provides the MPI library and gforker launcher. The notices preserve its MPICH, hwloc, json-c, OFI and UCX license files.
- The CUDA runtime retains the [NVIDIA CUDA Toolkit 12.6 agreement and supplement](https://docs.nvidia.com/cuda/archive/12.6.3/eula/index.html). The GPU driver is supplied by the host.
- See [the component guide](../THIRD_PARTY.md) for solver build instructions and the runtime layout.
