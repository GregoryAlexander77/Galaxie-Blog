// The compile check's own application (CI, 2026-12-19): without it the blog's Application.cfc sends every request to the installer.
component {
	this.name = "galaxieCompileCheck";
}
