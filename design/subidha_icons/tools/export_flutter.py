#!/usr/bin/env python3
"""Exports the icons to Flutter, so the app can draw them without Rive.

    tools/export_flutter.py

Reads every icons/ic_*.rml and writes
    mobile/lib/core/widgets/line_icons.g.dart   one constant per icon
    mobile/test/support/line_icons_all.dart     a list of them all, for tests
The .rml files stay the source: change an icon there, then run this again.
It only reads the .rml files; it never writes them.
"""
import glob
import os
import re
import sys
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
MOBILE = os.path.join(PROJECT, '..', '..', 'mobile')
PROPS = {'x': 0, 'y': 1, 'rotation': 2, 'scaleX': 3, 'scaleY': 4, 'start': 5, 'end': 6, 'offset': 7}
INTERP = {'hold': 0, 'linear': 1, 'cubic': 2}


def num(v):
    """A number as short Dart source."""
    f = float(v)
    if f == int(f):
        return str(int(f))
    return repr(round(f, 7))


def nums(values):
    return '[' + ', '.join(num(v) for v in values) + ']'


def camel(name):
    parts = name.removeprefix('ic_').split('_')
    return parts[0] + ''.join(p.capitalize() for p in parts[1:])


def convert(path):
    root = ET.parse(path).getroot()
    board = root.find('Artboard')
    name = board.get('name')
    assert board.get('width') == '24' and board.get('height') == '24', name
    items, ids = [], {}

    def walk(el, parent):
        for child in el:
            if child.tag not in ('Node', 'Shape') or child.get('name') == 'Hit':
                continue
            index = len(items)
            fields = []
            if parent >= 0:
                fields.append(f'parent: {parent}')
            for attr, key, default in (('x', 'x', 0), ('y', 'y', 0), ('rotation', 'r', 0),
                                       ('scaleX', 'sx', 1), ('scaleY', 'sy', 1)):
                value = float(child.get(attr, default))
                if value != default:
                    fields.append(f'{key}: {num(value)}')
            if child.get('id'):
                ids[child.get('id')] = (index, None)
            items.append(fields)
            if child.tag == 'Node':
                walk(child, index)
                continue
            paths = []
            for p in child:
                if p.tag == 'PointsPath':
                    v = []
                    for vertex in p:
                        if vertex.tag == 'StraightVertex':
                            v += [0, vertex.get('x'), vertex.get('y'), vertex.get('radius', 0), 0]
                        elif vertex.tag == 'CubicMirroredVertex':
                            v += [1, vertex.get('x'), vertex.get('y'), vertex.get('rotation', 0),
                                  vertex.get('distance', 0)]
                        else:
                            sys.exit(f'{name}: vertex {vertex.tag} is not supported')
                    closed = ', closed: true' if p.get('isClosed') == 'true' else ''
                    paths.append(f'LinePath.points({nums(v)}{closed})')
                elif p.tag == 'Ellipse':
                    paths.append('LinePath.ellipse(' + nums([p.get('x', 0), p.get('y', 0), p.get('width'),
                                                             p.get('height')]) + ')')
                elif p.tag == 'Rectangle':
                    paths.append('LinePath.rect(' + nums([p.get('x', 0), p.get('y', 0), p.get('width'),
                                                          p.get('height'), p.get('cornerRadiusTL', 0)]) + ')')
                elif p.tag == 'Star':
                    paths.append('LinePath.star(' + nums([p.get('width'), p.get('height'), p.get('points', 5),
                                                          p.get('innerRadius', 0.5),
                                                          p.get('cornerRadius', 0)]) + ')')
                elif p.tag not in ('Stroke', 'Fill'):
                    sys.exit(f'{name}: {p.tag} inside a shape is not supported')
            paints = [p for p in child if p.tag in ('Stroke', 'Fill')]
            assert len(paints) == 1, f'{name}: a shape needs exactly one paint'
            paint = paints[0]
            fields.append('paths: [' + ', '.join(paths) + ']')
            if paint.tag == 'Fill':
                fields.append('fill: true')
            else:
                assert paint.get('thickness') == '1.75' and paint.get('cap') == 'round', name
            if paint.find('SolidColor').get('name') == 'Accent':
                fields.append('accent: true')
            trim = paint.find('TrimPath')
            if trim is not None:
                assert len(paths) == 1, f'{name}: a trimmed stroke needs a single path'
                fields.append('trim: ' + nums([trim.get('start', 0), trim.get('end', 1), trim.get('offset', 0)]))
                if trim.get('id'):
                    ids[trim.get('id')] = (index, 'trim')
            if child.get('name') == 'Active Fill':
                fields.append('active: true')

    walk(board, -1)
    play = next(a for a in board.iter('LinearAnimation') if a.get('name') == 'play')
    tracks = []
    for keyed in play.findall('KeyedObject'):
        index, kind = ids[keyed.get('objectId')]
        for prop in keyed.findall('KeyedProperty'):
            p = prop.get('property')
            assert (p in ('start', 'end', 'offset')) == (kind == 'trim'), f'{name}: {p}'
            keys = []
            frames = prop.findall('KeyFrameDouble')
            for i, key in enumerate(frames):
                interp = key.get('interpolationType')
                if interp is None:
                    assert i == len(frames) - 1, f'{name}: a key before the last has no interpolation'
                    interp = 'hold'
                ease = key.find('CubicEaseInterpolator')
                curve = [ease.get(k) for k in ('x1', 'y1', 'x2', 'y2')] if ease is not None else [0, 0, 1, 1]
                if interp == 'cubic' and ease is None:
                    interp = 'linear'
                keys += [key.get('frame'), key.get('value'), INTERP[interp]] + curve
            tracks.append(f'LineTrack({index}, {PROPS[p]}, {nums(keys)})')
    body = f"  static const {camel(name)} = LineIcon('{name}', {play.get('duration')}, [\n"
    body += ''.join(f'    LineItem({", ".join(f)}),\n' for f in items)
    body += '  ], [\n' + ''.join(f'    {t},\n' for t in tracks) + '  ]);\n'
    return name, body


def order():
    """The icons in the order of the prefix table in ICONS.md."""
    text = open(os.path.join(PROJECT, 'ICONS.md')).read()
    return re.findall(r'^\| \d+ \| `(ic_[a-z_]+)`', text, re.M)


def main():
    built = dict(convert(f) for f in glob.glob(os.path.join(PROJECT, 'icons', 'ic_*.rml')))
    names = [n for n in order() if n in built] + sorted(set(built) - set(order()))
    head = ('// GENERATED by design/subidha_icons/tools/export_flutter.py from the .rml icons.\n'
            '// Do not edit: change the icon in design/subidha_icons and export again.\n'
            '// dart format off\n')
    out = os.path.join(MOBILE, 'lib', 'core', 'widgets', 'line_icons.g.dart')
    with open(out, 'w') as f:
        f.write(head + "\nimport 'line_icon.dart';\n\n/// Every animated line icon in the app.\n"
                'abstract final class LineIcons {\n' + '\n'.join(built[n] for n in names) + '}\n')
    os.makedirs(os.path.join(MOBILE, 'test', 'support'), exist_ok=True)
    with open(os.path.join(MOBILE, 'test', 'support', 'line_icons_all.dart'), 'w') as f:
        f.write(head + "\nimport 'package:subidha360/core/widgets/line_icon.dart';\n\n"
                '/// Every icon, so a test can draw them all.\nconst allLineIcons = <LineIcon>[\n'
                + ''.join(f'  LineIcons.{camel(n)},\n' for n in names) + '];\n')
    print(f'exported {len(names)} icons to {os.path.normpath(out)}')


if __name__ == '__main__':
    main()
