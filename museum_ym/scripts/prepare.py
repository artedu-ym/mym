"""Run only inside GitHub Actions, after flutter create has generated a fresh project."""
import json
import plistlib
import re
import shutil
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(sys.argv[1]).resolve()
source = Path(__file__).resolve().parents[1] / 'app'
for item in ('lib', 'test', 'pubspec.yaml', 'analysis_options.yaml'):
    dest = root / item
    if dest.is_dir():
        shutil.rmtree(dest)
    if (source / item).is_dir():
        shutil.copytree(source / item, dest)
    else:
        shutil.copy2(source / item, dest)

art_dir = root / 'assets/art'
art_dir.mkdir(parents=True, exist_ok=True)
def fetch(url):
    for n in range(4):
        try:
            req = urllib.request.Request(url, headers={'User-Agent':'MuseumYM educational app / GitHub Actions'})
            with urllib.request.urlopen(req, timeout=45) as result:
                return result.read()
        except Exception:
            if n == 3: raise
            time.sleep(2 ** n)

# Search the museum's public API and verify that each selected work is public domain.
for filename, title, author, year in [('bedroom','The Bedroom','Vincent van Gogh','1889'),('water_lilies','Water Lilies','Claude Monet','1906')]:
    query = urllib.parse.urlencode({'q': f'{title} {author}', 'fields':'id,title,artist_display,date_display,image_id,is_public_domain', 'limit':50})
    results = json.loads(fetch('https://api.artic.edu/api/v1/artworks/search?' + query))
    matching = [r for r in results['data'] if r.get('title','').lower() == title.lower() and author.lower() in (r.get('artist_display') or '').lower() and year in (r.get('date_display') or '') and r.get('is_public_domain') and r.get('image_id')]
    if not matching:
        raise RuntimeError(f'Could not verify public domain artwork: {title}')
    art = matching[0]
        image_url = {
        'bedroom': 'https://upload.wikimedia.org/wikipedia/commons/5/50/Vincent_van_Gogh_-_The_Bedroom_-_1926.417_-_Art_Institute_of_Chicago.jpg',
        'water_lilies': 'https://upload.wikimedia.org/wikipedia/commons/6/65/Claude_Monet_-_Water_Lilies_-_1933.1157_-_Art_Institute_of_Chicago.jpg'
    }[filename]
    img_path = art_dir / (filename + '.jpg')
    img_path.write_bytes(fetch(image_url))
    with Image.open(img_path) as image:
        image.verify()
    print(f"Verified public-domain artwork {art['id']}: {art['title']}")

# Original cobalt icon. Draw large and downsample for clean edges.
icon = Image.new('RGB', (1024,1024), '#2458BD')
draw = ImageDraw.Draw(icon)
# White pin mark composed with circle and pointed tail.
draw.ellipse((235,130,789,684), fill='#FFFFFF')
draw.polygon([(267,526),(512,882),(757,526)], fill='#FFFFFF')
draw.ellipse((302,197,722,617), fill='#2458BD')
draw.line([(365,520),(365,325),(512,462),(659,325),(659,520)], fill='white', width=54, joint='curve')
resampling = Image.Resampling.LANCZOS

# Android system camera intent does not require CAMERA permission in this app.
manifest = root / 'android/app/src/main/AndroidManifest.xml'
ns = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', ns)
tree = ET.parse(manifest)
document = tree.getroot()
key = '{' + ns + '}'
application = document.find('application')
application.set(key+'label', 'MUSEUM_ym')
for name in ('android.permission.POST_NOTIFICATIONS',):
    if not any(p.get(key+'name') == name for p in document.findall('uses-permission')):
        document.insert(0, ET.Element('uses-permission', {key+'name':name}))
document.insert(0, ET.Element('uses-feature', {key+'name':'android.hardware.camera', key+'required':'false'}))
tree.write(manifest, encoding='utf-8', xml_declaration=True)

res = root / 'android/app/src/main/res'
for path in res.glob('mipmap-*/ic_launcher.png'):
    with Image.open(path) as old:
        size = old.size
    icon.resize(size, resampling).save(path)
(res / 'drawable').mkdir(exist_ok=True)
(res / 'drawable/ic_notification.xml').write_text('''<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
<path android:fillColor="#FFFFFFFF" android:pathData="M12,2C8.13,2 5,5.13 5,9c0,5.25 7,13 7,13s7,-7.75 7,-13c0,-3.87 -3.13,-7 -7,-7zM12,11.5A2.5,2.5 0,1 1,12,6.5A2.5,2.5 0,0 1,12,11.5z"/>
</vector>''')

# Preserve the dynamically referenced notification drawable during resource shrinking.
(res / 'raw').mkdir(exist_ok=True)
(res / 'raw/museum_keep.xml').write_text('<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/ic_notification"/>')

gradle = root / 'android/app/build.gradle.kts'
if not gradle.exists():
    raise RuntimeError('Expected Flutter Kotlin DSL Android template')
g = gradle.read_text()
g = re.sub(r'compileSdk\s*=\s*[^\n]+', 'compileSdk = maxOf(flutter.compileSdkVersion, 35)', g, count=1)
if 'compileOptions {' not in g:
    raise RuntimeError('Missing Flutter compileOptions')
g = g.replace('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', 1)
g += '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n    implementation("androidx.window:window:1.0.0")\n    implementation("androidx.window:window-java:1.0.0")\n}\n'
gradle.write_text(g)
# No WorkManager/home_widget dependency is used. Keep a rule file for future release expansion.
(root / 'android/app/proguard-rules.pro').write_text('# No extra keep rules required by the current dependencies.\n')

project = root / 'ios/Runner.xcodeproj/project.pbxproj'
project_text = project.read_text()
project_text = re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = com\.mym\.[^;]+;', lambda m: 'PRODUCT_BUNDLE_IDENTIFIER = com.mym.museumYm.RunnerTests;' if 'RunnerTests' in m.group(0) else 'PRODUCT_BUNDLE_IDENTIFIER = com.mym.museumYm;', project_text)
project.write_text(project_text)
info = root / 'ios/Runner/Info.plist'
with info.open('rb') as f:
    plist = plistlib.load(f)
plist.update({
    'CFBundleDisplayName': 'MUSEUM_ym',
    'CFBundleName': 'MUSEUM_ym',
    'NSCameraUsageDescription': '작품을 촬영하여 개인 감상 기록을 만들기 위해 카메라를 사용합니다.',
    'NSPhotoLibraryUsageDescription': '작품 사진을 감상 기록에 활용하기 위해 사진 접근 권한이 필요할 수 있습니다.',
})
with info.open('wb') as f:
    plistlib.dump(plist,f,sort_keys=False)
# Foreground iOS notifications. Preserve Flutter's current lifecycle/template.
delegate = root / 'ios/Runner/AppDelegate.swift'
d = delegate.read_text()
if 'import UserNotifications' not in d:
    d = 'import UserNotifications\n' + d
if 'UNUserNotificationCenter.current().delegate' not in d:
    marker = ') -> Bool {'
    if marker not in d:
        raise RuntimeError('Flutter AppDelegate template changed; update notification delegate injection.')
    d = d.replace(marker, marker+'\n    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate',1)
delegate.write_text(d)
icons = root / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for path in icons.glob('*.png'):
    with Image.open(path) as old:
        size = old.size
    icon.resize(size, resampling).save(path)

print('Platform metadata, permissions and app icons prepared.')
