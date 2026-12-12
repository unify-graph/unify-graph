# Static site

`index.html` contains page markup. Styles live in `site/css/site.css`; classic scripts live in
`site/js/*.js` and share one global scope in load order.

Generated data is written to `site/data/` and entity pages to `site/entity/` by the build scripts.
Both directories are build output; edit the CUE model and generators, not the generated files.

Third-party libraries must live in `site/vendor/`. The site must make no cross-host runtime requests;
the DugganUSA search is initiated only by a button press.

Adding a view requires:

1. a navigation button in `site/index.html`;
2. an entry in `VIEWS` in `site/js/core.js`;
3. a branch in `switchView` in `site/js/app.js`;
4. a script tag in `site/index.html`.

Run `just site-smoke` after view or layout changes.
