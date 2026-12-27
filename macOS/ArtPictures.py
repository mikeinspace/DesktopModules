#!/usr/bin/env python3
"""Downloads Art Gallery's paintings into Resources/Art and writes art.json. Then run WebExtras.py for the web app.
It keeps pictures it already has, so delete one to fetch it again. Remove those after it when the order of the works changes.
Needs Pillow. Every picture comes from the National Gallery of Art's open-access collection or is marked public domain or CC0
on Wikimedia Commons, which is checked again each time. Add only artists whose work is in the public domain, and for
Mondrian and Klee only works published before 1931."""
import csv, io, json, pathlib, sys, time, urllib.error, urllib.parse, urllib.request
from PIL import Image, ImageCms

# Some of these pictures have hundreds of millions of pixels.
Image.MAX_IMAGE_PIXELS = None
OUT = pathlib.Path(__file__).parent / "Resources/Art"
# Covers a double-size card at two pixels to a point, and an iPhone's at three.
COVER = (1120, 700)
NGA = "https://api.nga.gov/iiif/"
NGA_LIST = "https://raw.githubusercontent.com/NationalGalleryOfArt/opendata/main/data/published_images.csv"
FREE = ("Public domain", "CC0")

# Each work's title, year and source: a National Gallery of Art picture ID or a file on Wikimedia Commons.
# `trim` is the share of each edge to cut, where a picture shows bare canvas or a frame. `down` is where the slow move across
# a tall picture starts and ends, from 0 at its top to 1. The usual 0.22 to 0.58 can miss a face near the top.
# Keep a face in view the whole way.
ARTISTS = [
    ("leonardo", "Leonardo da Vinci", "Da Vinci", [
        ("Mona Lisa", "1503–1506", "Mona Lisa, by Leonardo da Vinci, from C2RMF retouched.jpg", {"down": [0.26, 0.1]}),
        ("The Last Supper", "1495–1498", "Leonardo da Vinci - The Last Supper high res.jpg"),
        ("Lady with an Ermine", "c. 1490", "Lady with an Ermine - Leonardo da Vinci - Google Art Project.jpg", {"down": [0.3, 0.14]}),
        ("Ginevra de’ Benci", "c. 1474–1478", "8f29e3c9-a289-4d53-abf0-31a66e9e98fa", {"down": [0.45, 0.25]}),
        ("Man in Red Chalk", "c. 1512", "Leonardo da Vinci - presumed self-portrait - WGA12798.jpg", {"down": [0.4, 0.2]}),
    ]),
    ("vangogh", "Vincent van Gogh", "Van Gogh", [
        ("The Starry Night", "1889", "Van Gogh - Starry Night - Google Art Project.jpg", {"trim": 0.012}),
        ("Farmhouse in Provence", "1888", "51c369a2-cc20-43f6-8262-25877c4377eb"),
        ("Roses", "1890", "bef8c58d-15ae-4649-b2ff-ae0ead24714e"),
        ("The Olive Orchard", "1889", "f07617e8-43ad-4954-8223-4b40dce37061"),
        ("La Mousmé", "1888", "a2e6da57-3cd1-4235-b20e-95dcaefed6c8", {"down": [0.16, 0]}),
        ("Self-Portrait", "1889", "54ee6643-e0f9-4b92-a1d2-441e5108724d", {"down": [0.28, 0.06]}),
    ]),
    ("monet", "Claude Monet", "Monet", [
        ("Woman with a Parasol", "1875", "99758d9d-c10b-4d02-a198-7e49afb1f3a6", {"down": [0.2, 0]}),
        ("Japanese Footbridge", "1899", "0b9cefb5-1ee4-401a-8154-8d4039191a28"),
        ("Garden at Vétheuil", "1881", "9fc88734-2f9a-4da8-8d46-2b570b201223"),
        ("Impression, Sunrise", "1872", "Monet - Impression, Sunrise.jpg"),
        ("Palazzo da Mula", "1908", "f339a180-c87a-446b-8605-060f7b53f1a3"),
    ]),
    ("hokusai", "Katsushika Hokusai", "Hokusai", [
        ("The Great Wave", "c. 1831", "Tsunami by hokusai 19th century.jpg"),
        ("Red Fuji", "c. 1831", "Red Fuji southern wind clear morning.jpg"),
        ("Storm below Fuji", "c. 1831", "Lightnings below the summit.jpg"),
        ("Kajikazawa", "c. 1831", "Kajikazawa in Kai province.jpg"),
        ("Lake Suwa", "c. 1831", "Lake Suwa in the Shinano province.jpg"),
    ]),
    ("klimt", "Gustav Klimt", "Klimt", [
        ("The Kiss", "1907–1908", "The Kiss - Gustav Klimt - Google Cultural Institute.jpg", {"down": [0.15, 0]}),
        ("Adele Bloch-Bauer I", "1907", "Gustav Klimt 046.jpg", {"down": [0.15, 0]}),
        ("Birch Forest", "1903", "Gustav Klimt, Birch Forest, 1903 - Paul G. Allen Collection.jpg"),
        ("Lady with a Fan", "1917–1918", "Gustav Klimt - Dame mit Fächer.jpeg", {"down": [0.2, 0]}),
    ]),
    ("mondrian", "Piet Mondrian", "Mondrian", [
        ("Lozenge Composition", "1921", "Piet Mondrian - Lozenge Composition with Yellow, Black, Blue, Red, and Gray - 1957.307 - Art Institute of Chicago.jpg"),
        ("The Gray Tree", "1911", "Gray Tree 1911.jpg"),
        ("Farm near Duivendrecht", "c. 1916", "Piet Mondrian - Farm near Duivendrecht - 2001.479 - Art Institute of Chicago.jpg"),
        ("Farm in the Evening", "c. 1916", "Piet Mondrian - Farm Near Duivendrecht, in the Evening - 1987.359 - Dallas Museum of Art.jpg", {"trim": 0.02}),
    ]),
    ("turner", "J. M. W. Turner", "Turner", [
        ("The Fighting Temeraire", "1839", "The Fighting Temeraire, JMW Turner, National Gallery.jpg"),
        ("Keelmen by Moonlight", "1835", "c1e33e8d-ffe4-4d20-a267-87ffcf94f7ce"),
        ("Approach to Venice", "1844", "4f117b4f-4efe-4b2e-88e7-a01975003d95"),
        ("Mortlake Terrace", "1827", "d90b641f-b6fe-4fc4-a520-69accf46513b"),
    ]),
    ("cassatt", "Mary Cassatt", "Cassatt", [
        ("The Boating Party", "1893–1894", "f8b6727d-6998-4f2a-9708-8694b9c69f54", {"down": [0.3, 0]}),
        ("Girl in a Blue Armchair", "1878", "6dc9ca49-ea8c-4314-985a-ba2cfc3965cd"),
        ("On a Balcony", "1878–1879", "Mary Cassatt - On a Balcony - 1938.18 - Art Institute of Chicago.jpg", {"down": [0.25, 0]}),
        ("Girl Arranging Her Hair", "1886", "ab4c9497-a07d-4ea1-ae85-f0bd984ae36d", {"down": [0.25, 0]}),
    ]),
    ("klee", "Paul Klee", "Klee", [
        ("Senecio", "1922", "Paul Klee, 1922, Senecio, oil on gauze, 40.3 × 37.4 cm, Kunstmuseum Basel.jpg"),
        ("Full Moon", "1919", "Paul Klee - Vollmond - 15249 - Bavarian State Painting Collections.jpg", {"down": [0.5, 0.05]}),
        ("May Picture", "1925", "May Picture, 1925 - Paul Klee, MET DP-824-001.jpg", {"trim": 0.035}),
        ("Cold City", "1921", "Cold City, 1921 - Paul Klee, MET DP-818-001.jpg", {"trim": 0.035}),
        ("Adam and Little Eve", "1921", "Adam and Little Eve, 1921 - Paul Klee, MET DT1767.jpg", {"down": [0.45, 0.2]}),
    ]),
]


def read(url, form=None):
    """Waits as long as the server asks between tries."""
    data = urllib.parse.urlencode(form).encode() if form else None
    for _ in range(8):
        try:
            request = urllib.request.Request(url, data, {"User-Agent": "art-picture-fetch/1.0 (python-urllib)"})
            return urllib.request.urlopen(request, timeout=120).read()
        except urllib.error.HTTPError as error:
            if error.code != 429:
                raise
            wait = int(error.headers.get("Retry-After") or 10) + 5
            print(f"Waiting {wait} seconds, as asked", flush=True)
            time.sleep(wait)
    sys.exit(f"Still refused: {url}")


def commons(names):
    """Each file's address at 1280 pixels wide, which is one of the sizes Wikimedia keeps. Wikimedia asks programs not to fetch the originals."""
    found = {}
    for start in range(0, len(names), 40):
        answer = json.loads(read("https://commons.wikimedia.org/w/api.php", {
            "action": "query", "format": "json", "prop": "imageinfo", "iiprop": "url|extmetadata", "iiurlwidth": 1280,
            "iiextmetadatafilter": "LicenseShortName", "titles": "|".join("File:" + name for name in names[start:start + 40])}))
        for page in answer["query"]["pages"].values():
            name = page["title"].removeprefix("File:")
            if "imageinfo" not in page:
                sys.exit(f"Not on Wikimedia Commons: {name}")
            info = page["imageinfo"][0]
            license = info["extmetadata"]["LicenseShortName"]["value"]
            if license not in FREE:
                sys.exit(f"{name} is {license}")
            found[name] = info["thumburl"]
    return found


def opened(data):
    """The picture in sRGB. A JPEG far larger than needed is read at a fraction of its size."""
    picture = Image.open(io.BytesIO(data))
    profile = picture.info.get("icc_profile")
    picture.draft("RGB", (2 * COVER[0], 2 * COVER[1]))
    picture = picture.convert("RGB")
    if profile:
        picture = ImageCms.profileToProfile(picture, ImageCms.ImageCmsProfile(io.BytesIO(profile)), ImageCms.createProfile("sRGB"))
    return picture


def fetch(url, trim, path):
    picture = opened(read(url))
    across, down = round(picture.width * trim), round(picture.height * trim)
    picture = picture.crop((across, down, picture.width - across, picture.height - down))
    scale = max(COVER[0] / picture.width, COVER[1] / picture.height)
    if scale < 1:
        picture = picture.resize((round(picture.width * scale), round(picture.height * scale)), Image.LANCZOS)
    picture.save(path, quality=82, optimize=True, progressive=True)


def main():
    works = [work for *_, list_ in ARTISTS for work in list_]
    ours = {work[2] for work in works if "." not in work[2]}
    rows = csv.DictReader(io.StringIO(read(NGA_LIST).decode("utf-8")))
    closed = ours - {row["uuid"] for row in rows if row["uuid"] in ours and row["openaccess"] == "1"}
    if closed:
        sys.exit(f"Not open access: {closed}")
    links = commons([work[2] for work in works if "." in work[2]])
    links |= {key: f"{NGA}{key}/full/!2000,2000/0/default.jpg" for key in ours}

    OUT.mkdir(parents=True, exist_ok=True)
    wanted, artists = {"art.json"}, []
    for id_, name, short, list_ in ARTISTS:
        entries = []
        for number, (title, year, source, *more) in enumerate(list_, 1):
            file, more = f"{id_}-{number}", more[0] if more else {}
            if not (OUT / f"{file}.jpg").exists():
                fetch(links[source], more.get("trim", 0), OUT / f"{file}.jpg")
                print(file, flush=True)
                time.sleep(3)
            page = NGA + source if source in ours else "https://commons.wikimedia.org/wiki/File:" + source.replace(" ", "_")
            entries.append({"file": file, "title": title, "year": year, "source": page}
                           | ({"down": more["down"]} if "down" in more else {}))
            wanted.add(f"{file}.jpg")
        artists.append({"id": id_, "name": name, "short": short, "works": entries})
    for old in OUT.iterdir():
        if old.name not in wanted:
            old.unlink()
    (OUT / "art.json").write_text(json.dumps({"artists": artists}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
