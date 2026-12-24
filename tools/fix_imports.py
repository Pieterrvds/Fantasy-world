"""Zet de texturen op mipmaps (nodig voor 3D) en verkleint ze voor het web. Na de eerste import uitvoeren."""
import glob, re
for f in glob.glob("textures/*.import"):
    s = open(f).read()
    lossless = "foliage" in f or "far_plants" in f
    s = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", s)
    s = re.sub(r"compress/mode=\d", "compress/mode=%d" % (0 if lossless else 1), s)
    s = re.sub(r"compress/lossy_quality=[\d.]+", "compress/lossy_quality=0.82", s)
    s = re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", s)
    open(f, "w").write(s)
