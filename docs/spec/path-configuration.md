# Path configuration

Invoicing serves `GET /native/path_configuration/ios.json` from a controller (contract item 2 in `README.md`); `App/path-configuration.json` is the bundled fallback with the same rules.

```json
{ "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["/new$", "/edit$"], "properties": { "pull_to_refresh_enabled": false } },
    { "patterns": ["^/session/new$"], "properties": { "presentation": "replace_root", "pull_to_refresh_enabled": false } } ] }
```

- `.*`: every page opens in the default context with pull to refresh.
- Forms (new and edit invoice or customer, the send form) have no pull to refresh: a pull would reload the form and drop what was typed. Later rules win.
- `/session/new` (Invoicing's own sign-in page, Rails 8 authentication) replaces the root. The app itself takes `/session/new` out of the tab bar first (`native-tabs.md` NT-15), so the rule is only the Navigator's fallback (`rails-hotwire-native` `auth.md`, "The app's own login"). A signed-out request is a 302 there.
- No `modal` rule in v1: a sheet needs `refresh_or_redirect_to` on Invoicing's side and nothing asks for one yet.
- PDFs and the mite export never reach the path configuration: `LinkPolicy` takes them first (`files.md`).
- A server rule that needs a newer app build is served only once that build is installed.
