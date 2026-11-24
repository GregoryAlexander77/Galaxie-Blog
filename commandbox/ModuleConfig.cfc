/*
	The galaxie commands for CommandBox (2026-11-23). COMMANDBOX.md says how to install them; README.md in this folder lists them.
	The commands are in commands/galaxie/. What they share (finding the blog's folder, its version, the API, releases) is in
	models/GalaxieHelper.cfc.
*/
component {

	this.name = "commandbox-galaxie";
	this.author = "Gregory Alexander";
	this.webUrl = "https://galaxieblog.org";

	function configure() {
		binder.map("GalaxieHelper@galaxie").to("#moduleMapping#.models.GalaxieHelper");
	}

}
