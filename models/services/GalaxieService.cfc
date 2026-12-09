component displayName="GalaxieService" output="true" hint="What the services split out of Galaxie.cfc share (2026-11-22): the same helper objects Galaxie.cfc makes, the blog's settings (the same struct Galaxie.cfc keeps, so a change is seen everywhere) and Galaxie.cfc itself as variables.blog. Every service in this folder extends it and is made by Galaxie.cfc's init." {

	variables.utils = createObject("component", application.utilsComponentPath);
	variables.roles = structNew();
	try {
		RendererObj = createObject("component", application.rendererComponentPath);
		UtilsObj = createObject("component", application.utilsComponentPath);
	} catch (any cfcatch) {
	}
	variables.cfgFile = application.blogIniPath;

	public any function init(required any blog hint="Galaxie.cfc (application.blog).") output="false" hint="Keeps Galaxie.cfc and its settings." {
		variables.blog = arguments.blog;
		variables.instance = arguments.blog.getInstanceData();
		return this;
	}

	package void function announce(required string name, struct data=structNew()) output="false" hint="Tells application.blog.hooks that something just happened (2026-11-22). Never stops the save that calls it." {
		try {
			if (structKeyExists(variables.blog, "hooks")) {
				variables.blog.hooks.announce(arguments.name, arguments.data);
			}
		} catch (any cfcatch) {
			try {
				cflog(file="galaxieHooks", type="error", text="Announcing #arguments.name# failed: #cfcatch.message#");
			} catch (any cfcatch) {
			}
		}
	}
}
