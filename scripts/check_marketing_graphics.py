"""Verify the two Play packages against the exported website screenshots."""

from pathlib import Path
from zipfile import ZipFile

from PIL import Image

APPS = Path(__file__).resolve().parents[1] / "apps"
APP = APPS / "parable-bloom"
GALLERY = APPS / "parable-bloom-site/public/screenshots"


def check_listing(season: str) -> None:
    archive = APP / f"build/play-{season}.zip"
    suffix = "-christmas" if season == "christmas" else ""
    graphic = APP / f"assets/images/feature-graphic{suffix}-1024x500.png"
    with ZipFile(archive) as bundle:
        if bundle.testzip() or bundle.read("images/featureGraphic.png") != graphic.read_bytes():
            raise ValueError(f"Invalid archive or mismatched graphic in {archive}")
        with Image.open(graphic) as banner:
            banner.load()
            if banner.size != (1024, 500) or banner.format != "PNG" or banner.mode != "RGB":
                raise ValueError(f"Invalid Play feature graphic: {graphic}")
        for filename in ("title.txt", "short_description.txt", "full_description.txt"):
            if not bundle.read(filename).strip():
                raise ValueError(f"Empty {filename} in {archive}")
        shots = sorted(n for n in bundle.namelist() if n.startswith("images/phoneScreenshots/"))
        if len(shots) != 8 or len({bundle.getinfo(n).CRC for n in shots}) != 8:
            raise ValueError(f"Expected eight distinct screenshots in {archive}")
        for name in shots:
            source = GALLERY / Path(name).name.split("_", 1)[1]
            if bundle.read(name) != source.read_bytes():
                raise ValueError(f"Screenshot differs from {source}")
            with Image.open(source) as frame:
                frame.load()
                if frame.size != (1080, 2424) or frame.format != "JPEG":
                    raise ValueError(f"Unexpected phone screenshot: {source}")
    print(f"Verified {archive.name}")


if __name__ == "__main__":
    for listing in ("garden", "christmas"):
        check_listing(listing)
