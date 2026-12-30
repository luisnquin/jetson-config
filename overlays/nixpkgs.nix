[
  (_final: prev: {
    pythonPackagesExtensions =
      prev.pythonPackagesExtensions
      ++ [
        (_pythonFinal: pythonPrev:
          # only jetpack's firmware env uses 3.12, which hydra does not cache
          prev.lib.optionalAttrs pythonPrev.isPy312 {
            joblib = pythonPrev.joblib.overridePythonAttrs {doCheck = false;};
            jaraco-text = pythonPrev.jaraco-text.overridePythonAttrs {doCheck = false;};
            distutils = pythonPrev.distutils.overridePythonAttrs {doCheck = false;};
            lz4 = pythonPrev.lz4.overridePythonAttrs {doCheck = false;};
          })
      ];
  })

  # cross only, so the native system keeps using the binary cache
  (_final: prev:
    prev.lib.optionalAttrs (prev.stdenv.buildPlatform != prev.stdenv.hostPlatform) {
      libdrm = prev.libdrm.override {withValgrind = false;};

      nano = prev.nano.overrideAttrs (old: {
        patches = (old.patches or []) ++ [./patches/nano/declare-close-in-open.patch];
      });
    })
]
