# Risk test results (2027-01-01)

| Check | Result |
|---|---|
| Safari fields | Readable: role, label and length. Password box is `AXSecureTextField`, and secure input turns on. |
| Chrome fields | Readable once the window's element tree has been walked. `AXManualAccessibility` is unsupported and not needed. Password box is `AXSecureTextField`. Tested in a separate Chrome with a self-filling page. |
| Search and address bars | Web search boxes are `AXSearchField`. Address bars are labelled "smart search field" and "Address and search bar". |
| VS Code terminal | Looks like an ordinary text field labelled "Terminal 1, …", so it needs its own rule. |
| Dragging to Safari and Chrome | Accepted as a copy; the source file remains. |
| Dragging to Finder and a chat app | Not yet tested. |
| TextEdit | Not yet tested. |
| Accessibility permission after a rebuild | Still granted. |
