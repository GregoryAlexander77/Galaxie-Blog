"""Builds kendo.galaxie.pro.min.js: a smaller Kendo UI Professional script for the blog's public pages.

For blogs that use Kendo UI Professional (Blog Options, Kendo). Kendo UI Professional is licensed, so Galaxie Blog cannot ship
this file: build it once from your own licensed Kendo folder.

Usage (Python 3, from any folder):
    python build-kendo-pro-bundle.py <your Kendo folder>/js <your Kendo folder>/js/kendo.galaxie.pro.min.js
For example:
    python build-kendo-pro-bundle.py C:/inetpub/wwwroot/blog/common/libs/kendo/js C:/inetpub/wwwroot/blog/common/libs/kendo/js/kendo.galaxie.pro.min.js

Then reinit the blog. A post that needs Kendo Professional loads kendo.galaxie.pro.min.js (about 1 MB with Kendo 2019 R2)
instead of kendo.all.min.js (about 3.5 MB). includes/templates/head.cfm makes the choice, and still loads kendo.all.min.js for a
post that names a widget that is not in this file. The administrative site always uses kendo.all.min.js. Delete the file to go
back. Build it again after you update Kendo.

The file has the widgets the public pages and Kendo Grid posts use (the TOP list below) and everything they need, in
kendo.all.min.js's order. To add a widget, add it to TOP here and to kendoProBundleWidgets in head.cfm.
"""
import os
import re
import sys

SRC, OUT = sys.argv[1], sys.argv[2]

# The widgets asked for. Their dependencies are added automatically.
TOP = """core userevents data.odata data.xml data binder fx validator draganddrop mobile.scroller resizable selectable popup list
calendar virtuallist multiselect menu panelbar pager responsivepanel splitter window
button dateinput datepicker timepicker datetimepicker autocomplete dropdownlist combobox numerictextbox sortable tooltip
notification tabstrip
grid excel pdf""".split()


def path(name):
    return os.path.join(SRC, 'kendo.%s.min.js' % name)


def deps(name):
    text = open(path(name), encoding='utf-8', errors='replace').read()
    m = re.search(r'define\("kendo\.' + re.escape(name) + r'\.min",\[([^\]]*)\]', text)
    if not m:
        return []
    out = []
    for d in m.group(1).split(','):
        d = d.strip().strip('"')
        # Only whole component files (kendo.x.min). Inner modules such as "pdf/core" live inside their component's file.
        if d.startswith('kendo.') and d.endswith('.min'):
            out.append(d[len('kendo.'):-len('.min')])
    return out


need = set()


def walk(name):
    if name in need:
        return
    if not os.path.exists(path(name)):
        sys.exit('Missing ' + path(name))
    need.add(name)
    for d in deps(name):
        walk(d)


for t in TOP:
    walk(t)

# kendo.all.min.js's order puts every module after the ones it needs.
allText = open(path('all'), encoding='utf-8', errors='replace').read()
order = []
for m in re.finditer(r'define\("kendo\.([a-z.0-9]+)\.min"', allText):
    if m.group(1) not in order:
        order.append(m.group(1))
missing = need - set(order)
if missing:
    sys.exit('Not in kendo.all.min.js: ' + ' '.join(sorted(missing)))

with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
    f.write('/** Kendo UI Professional condensed bundle for Galaxie Blog (build-kendo-pro-bundle.py): %s. '
            'Copyright Progress Software Corporation. Licensed Kendo UI files. */\n' % ' '.join(n for n in order if n in need))
    for n in order:
        if n not in need:
            continue
        t = open(path(n), encoding='utf-8-sig', errors='strict').read()
        t = re.sub(r'\A/\*\*.*?\*/\s*', '', t, flags=re.S)
        t = re.sub(r'//# sourceMappingURL=[^\r\n]*\s*\Z', '', t)
        f.write(t.rstrip() + '\n')
print(len(need), 'components,', os.path.getsize(OUT), 'bytes')
