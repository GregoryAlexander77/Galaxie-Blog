# The galaxie commands for CommandBox

This folder is a CommandBox module. It adds the `galaxie` commands: `galaxie info`, `galaxie update`, `galaxie backup`,
`galaxie api` and `galaxie plugin list | create | install | remove`. [COMMANDBOX.md](../COMMANDBOX.md) explains how to
install and use them.

It runs in CommandBox, not in the blog: the `Application.cfc` here makes the blog answer "not found" for this folder, and
the Docker image leaves it out.

- `ModuleConfig.cfc`: the module.
- `models/GalaxieHelper.cfc`: what the commands share (the blog's folder and version, `.env`, the API, the plugin folders,
  Galaxie's releases on GitHub).
- `commands/galaxie/`: one file for each command. `commands/galaxie/plugin/` holds the plugin commands.

To work on the commands, link this folder into CommandBox once, so every change is used right away:

```
cd commandbox
box package link
```

`box reload` then loads the changed files.
