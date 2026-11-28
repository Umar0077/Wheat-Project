# Sample image provenance

Eight unmodified test photos were retrieved by byte range from the public research dataset **Wheat disease images (small dataset)**, Zenodo record 7573133:
https://zenodo.org/records/7573133

Archive: Long 2023 Plant Path 999 photos.zip. Labels follow filename prefixes. These photos are test fixtures only and are not bundled in the application. They are not an independent accuracy benchmark, and training overlap with the supplied models is unknown. No loose-smut sample is included.

Additional leaf-rust examples come from the public WFD gallery: https://wfd.sysbio.ru/leaf_rust.html . Citation: Genaev et al., Image-Based Wheat Fungi Diseases Identification by Deep Learning, Plants 2021, https://doi.org/10.3390/plants10081500 . Original images are preserved. The WFD data permit multiple disease tags, so its leaf-rust gallery membership is not proof of a single exclusive diagnosis. `WFD_leaf_rust_44.jpg` is the image `cfcfc7c7c7c7c747.jpg` on a neutral background; its visible section is used for segmentation QA, not a ground-truth percentage benchmark.
