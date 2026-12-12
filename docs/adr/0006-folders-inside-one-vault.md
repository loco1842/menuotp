# Folders inside one Vault

The user wanted to keep Work, Personal and Testing Accounts apart. Each Account can be filed in at most one Folder; Folders are stored in the same Vault blob (ADR-0001), so there is still one Keychain item, one Backup and one Export that cover every Folder. We chose this over separate Vaults (one Keychain item each, switched between), which would isolate them fully but means switching to see other Accounts and multiplies Backups and passwords.

## Consequences

The Manage window's Accounts tab has three columns, like Mail: Folders (All Accounts, each Folder, No Folder, with counts; + / −; right-click to rename or delete; drop Accounts on a Folder to move them), the filtered Account list, and the detail. It won a prototype against one list grouped by Folder and a sortable table with an inspector (branch `prototype/accounts-tab`). The popover shows one Folder at a time through a switcher (All plus each Folder) and remembers the last one; the filter searches inside it. Deleting a Folder keeps its Accounts, unfiled. Reordering inside a Folder only swaps those Accounts among the places they already hold. Backups carry Folders; restoring matches them to existing Folders by name (ignoring case) and creates the rest. Vaults and Backups saved before Folders load with none. Builds older than this ignore Folders and drop them if they save the Vault.
