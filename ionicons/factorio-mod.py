#! /usr/bin/env python3
import argparse
import hashlib
import io
import json
import re
import shutil
import subprocess
import sys
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent

mod_name = 'ionicons'
mod_version = '2.1.3'
main_key = 'ionic-icons'

src_dir = HERE / 'ionicons-src'
svg_dir = src_dir / 'src' / 'svg'
out_root = HERE / 'out'
mod_dir = out_root / mod_name
stamp_file = out_root / '.stamp'
icon_subdir = 'graphics/icons/'
png_dir = mod_dir / 'graphics' / 'icons'
locale_dir = mod_dir / 'locale' / 'en'
png_size = 64
png_margin = 8

info = {
    'name': mod_name,
    'version': mod_version,
    'title': 'Ionicons virtual signals',
    'author': 'egladil',
    'contact': '',
    'homepage': 'https://github.com/ionic-team/ionicons',
    'factorio_version': '2.1',
    'dependencies': ['base >= 2.1.24'],
    'description': 'Adds virtual signals for all icons from the Ionicons set.',
}


def source_stamp() -> str:
    rev = subprocess.run(['git', '-C', str(src_dir), 'rev-parse', 'HEAD'],
                         capture_output=True, text=True, check=True).stdout.strip()
    return hashlib.sha256(Path(__file__).read_bytes()).hexdigest() + ':' + rev


def convert_icons():
    from cairosvg import svg2png
    from PIL import Image, ImageOps

    shutil.copyfile(src_dir / 'LICENSE', png_dir / 'LICENSE')

    icon_names = []
    for svg_file in sorted(svg_dir.iterdir(), key=lambda p: p.name):
        if not svg_file.is_file() or svg_file.suffix.lower() != '.svg':
            continue

        print('Converting {}'.format(svg_file.name), flush=True)
        icon_name = svg_file.stem

        try:
            inner = png_size - 2 * png_margin
            png_data = svg2png(bytestring=svg_file.read_bytes(),
                               output_width=inner, output_height=inner)
            png_image = Image.open(io.BytesIO(png_data))
            png_image = ImageOps.expand(png_image, border=png_margin)
            png_image.save(png_dir / (icon_name + '.png'), format='png')
            icon_names.append(icon_name)
        except Exception:
            print('Failed to convert svg to png', flush=True)
            print(traceback.format_exc())
    return icon_names


def write_data_lua(icon_names):
    base_names = {re.sub(r'-(outline|sharp)$', '', n) for n in icon_names}
    icon_indices = {name: i for i, name in enumerate(sorted(base_names))}

    logo_group = main_key + '-logo'
    filled_group = main_key + '-filled'
    outline_group = main_key + '-outline'
    sharp_group = main_key + '-sharp'
    icon_groups = [logo_group, outline_group, filled_group, sharp_group]

    with open(mod_dir / 'data.lua', 'wt', encoding='utf-8', newline='\n') as f:
        f.write('''
local icon_dir = "__{0}__/{1}"
local icon_background = {{
  icon = "__base__/graphics/icons/signal/signal_white.png",
  icon_size = 64,
}}

data:extend(
{{
  {{
    type = "item-group",
    name = "{3}",
    order = "z-{3}",
    icon_size = 64,
    icons = {{
      icon_background,
      {{
        icon = icon_dir .. "logo-ionic.png",
        icon_size = {2},
        scale = 0.5,
      }},
    }},
  }},
}})
'''.format(mod_name, icon_subdir, png_size, main_key))

        for idx, group in enumerate(icon_groups):
            f.write('''
data:extend(
{{
  {{
    type = "item-subgroup",
    name = "{0}-sub",
    group = "{2}",
    order = "z-{2}-{1}",
  }},
}})
'''.format(group, idx, main_key))

        f.write('local p = {}')
        for icon_name in icon_names:
            lower_name = icon_name.lower()
            base_name = re.sub(r'-(outline|sharp)$', '', icon_name)
            icon_index = icon_indices.get(base_name, 'z')

            if lower_name.startswith('logo-'):
                subgroup = logo_group
            elif lower_name.endswith('-outline'):
                subgroup = outline_group
            elif lower_name.endswith('-sharp'):
                subgroup = sharp_group
            else:
                subgroup = filled_group
            subgroup += '-sub'

            f.write('''
p = table.deepcopy(data.raw["virtual-signal"]["signal-everything"])
p.type = "virtual-signal"
p.name = "signal-{4}-{0}"
p.subgroup = "{1}"
p.order = "{4}-{2:04}-{0}"
p.icon = nil
p.icon_size = 64
p.icons = {{
  icon_background,
  {{
    icon = icon_dir .. "{0}.png",
    icon_size = {3},
  }},
}}
data:extend({{p}})
'''.format(icon_name, subgroup, icon_index, png_size, main_key))


def make_loc(name):
    base = re.sub(r'-(outline|sharp|filled)$', '', name)
    base = re.sub(r'^logo-', '', base)
    base = re.sub(r'-', ' ', base).title()

    if name.startswith('logo-'):
        return base
    elif name.endswith('-outline'):
        return base + ' (outline)'
    elif name.endswith('-sharp'):
        return base + ' (sharp)'
    else:
        return base + ' (filled)'


def write_locale(icon_names):
    with open(locale_dir / 'strings.cfg', 'wt', encoding='utf-8', newline='\n') as f:
        f.write('[item-group-name]\n{0}={1}\n'.format(
            main_key, re.sub(r'-', ' ', main_key).title()))
        f.write('[virtual-signal-name]\n')
        for icon_name in icon_names:
            f.write('signal-{0}-{1}={2}\n'.format(main_key, icon_name, make_loc(icon_name)))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--force', action='store_true',
                    help='regenerate even if inputs are unchanged')
    args = ap.parse_args()

    if not svg_dir.is_dir():
        print('Missing {}: run "git submodule update --init ionicons/ionicons-src"'
              .format(svg_dir), file=sys.stderr)
        return 1

    stamp = source_stamp()
    if (not args.force and stamp_file.is_file() and (mod_dir / 'info.json').is_file()
            and stamp_file.read_text(encoding='utf-8') == stamp):
        print('ionicons: up to date, skipping generation')
        return 0

    shutil.rmtree(mod_dir, ignore_errors=True)
    png_dir.mkdir(parents=True)
    locale_dir.mkdir(parents=True)

    (mod_dir / 'info.json').write_text(json.dumps(info, indent=2) + '\n', encoding='utf-8')

    icon_names = convert_icons()
    write_data_lua(icon_names)
    write_locale(icon_names)

    stamp_file.write_text(stamp, encoding='utf-8')
    print('ionicons: generated {} icons in {}'.format(len(icon_names), mod_dir))
    return 0


if __name__ == '__main__':
    sys.exit(main())
