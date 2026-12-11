import test from 'node:test';
import assert from 'node:assert/strict';
import { dependencies, selectProducts, directiveUris, productGraphs, products } from '../affected.mjs';
import { brandHtml } from '../web-branding.mjs';

const catalog = { fitflow: {}, tracker: {} };
const graph = (files, uncertain = false) => ({ files: new Set(files), uncertain });
const graphs = {
  fitflow: graph(['frontend/lib/fit.dart', 'frontend/lib/shared.dart']),
  tracker: graph(['frontend/lib/tracker.dart', 'frontend/lib/shared.dart']),
};
test('Dart imports inside comments and prompt strings are not dependencies', () => {
  const source = `
    // import 'not-real.dart';
    /* outer /* import 'nested.dart'; */ export 'comment.dart'; */
    import 'real.dart' if (dart.library.html) 'real_web.dart';
    part of 'parent.dart';
    const prompt = r'''import 'prompt.dart'; export 'more-prompt.dart';''';
    final label = "Please export this; import 'nothing.dart';";
    export 'shared.dart';
  `;
  assert.deepEqual(directiveUris(source), ['real.dart', 'real_web.dart', 'shared.dart']);
});
test('exclusive changes build one product; shared dependencies build both', () => {
  assert.deepEqual(selectProducts(['frontend/lib/fit.dart'], graphs, catalog), ['fitflow']);
  assert.deepEqual(selectProducts(['frontend/lib/shared.dart'], graphs, catalog), ['fitflow', 'tracker']);
});
test('unknown, deleted, moved files and assets conservatively build all products', () => {
  for (const file of ['frontend/lib/deleted.dart', 'frontend/assets/logo.png', 'frontend/pubspec.lock', 'scripts/ci/products.json', '.node-version', '.github/actions/setup-flutter/action.yml']) {
    assert.deepEqual(selectProducts([file], graphs, catalog), ['fitflow', 'tracker']);
  }
  assert.deepEqual(selectProducts(['README.md'], graphs, catalog), []);
  assert.deepEqual(selectProducts(['frontend/lib/fit.dart'], { ...graphs, tracker: graph([], true) }, catalog), ['fitflow', 'tracker']);
});
test('dependency graph follows cycles, exports, parts, package and conditional imports', () => {
  const files = {
    'frontend/lib/main.dart': "import 'a.dart' if (dart.library.html) 'web.dart'; export 'package:flow_os/shared.dart'; import 'package:flutter/material.dart';",
    'frontend/lib/a.dart': "part 'model.g.dart'; import 'main.dart';",
    'frontend/lib/web.dart': '', 'frontend/lib/shared.dart': '', 'frontend/lib/model.g.dart': '',
  };
  const read = file => { if (!(file in files)) throw new Error('Missing'); return files[file]; };
  const result = dependencies('lib/main.dart', read);
  assert.equal(result.uncertain, false);
  assert.deepEqual([...result.files].sort(), Object.keys(files).sort());
  delete files['frontend/lib/model.g.dart'];
  assert.equal(dependencies('lib/main.dart', read).uncertain, true);
});
test('branding preserves viewport, description, theme and capability metadata', () => {
  const metadata = '<meta name="theme-color" content="#FF6D00"><meta content="width=device-width" name="viewport"><meta name="description" content="Keep me"><meta name="apple-mobile-web-app-capable" content="yes">';
  const html = '<title>FitFlow</title>' + metadata + '<meta content="FitFlow" name="apple-mobile-web-app-title">';
  const branded = brandHtml(html, 'Triforce');
  assert.ok(branded.includes(metadata));
  assert.ok(branded.includes('<title>Triforce</title>'));
  assert.ok(branded.includes('<meta content="Triforce" name="apple-mobile-web-app-title">'));
});

test('registered products have complete local import graphs and select their own entrypoint', () => {
  const graphs = productGraphs();
  for (const [name, product] of Object.entries(products)) {
    assert.equal(graphs[name].uncertain, false, `${name} has unresolved local imports`);
    assert.deepEqual(selectProducts([`frontend/${product.entrypoint}`], graphs), [name]);
  }
});
