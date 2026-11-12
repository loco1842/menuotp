# 04: Edit, delete, reorder and Duplicates in the Manage window

**What to build:** the Manage window's Accounts tab becomes the full sidebar + detail layout from prototype variant A. Selecting an Account shows its edit form, where I can change the Display Name, Issuer, Label and Link. The Secret is masked and read-only, the parameters and added date are shown read-only, and Delete asks for confirmation. Dragging Accounts in the sidebar reorders them in the popover too. Accounts whose Secret matches another Account's Secret show a Duplicate badge. Every change is saved immediately.

**Blocked by:** 01 (Walking skeleton)

**Status:** resolved

- [x] Editing metadata in MenuOTPCore can change Display Name, Issuer, Label and Link only; the Secret and parameters can't change
- [x] Clearing the Display Name falls back to showing the Issuer
- [x] Delete and move are saved through the store and reflected in the popover
- [x] Duplicate status is true only for an identical Secret; same Issuer + Label with a different Secret is not a Duplicate
- [ ] The sidebar shows a letter icon (generated locally, never fetched), main line, second line and Duplicate badge, with drag to reorder
- [ ] The edit form shows the Secret masked, the parameters read-only, and the added date with the Duplicate badge
- [ ] Delete Account… asks for confirmation and warns that its Codes will be lost

## Comments

Implemented on integration branch `menuotp-v1` (merge `9a4940b`; code-review fixes merged in `41278b9`). Ticked boxes are verified by `swift test --package-path MenuOTPKit` or the build; unticked boxes are built but need checking by hand in the signed app.

**Manual checks:** Sidebar letter icon/lines/Duplicate badge and drag-reorder reflected in popover; edit form masked Secret, read-only parameters, added date; Delete confirmation. Edits save debounced (500 ms) since the review fix; a pending edit is also saved on quit (`applicationWillTerminate`) — check that an edit typed right before Quit survives.
