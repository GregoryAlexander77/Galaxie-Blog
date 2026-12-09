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

	/* The acting user (2026-12-09). A service that changes the blog takes the user it works for as an "actor", instead of reading the
	session, so the browser (api/*.cfc) and the API (api/v1, tokens) call the same code:
	{ kind: "browser" or "api", userId, userName, capabilities (a list), tokenId (0 for the browser) }.
	api/ApiBase.cfc sessionActor() makes the browser's; actorForUser makes one for a token's user. */

	public struct function actorForUser(required string userName, string kind="api", numeric tokenId=0) output="false" hint="The actor for an active user of this blog, with the capabilities of their roles. An empty struct when there's no such active user." {
		var users = variables.blog.users;
		var userId = users.getUserIdByUserName(trim(arguments.userName));
		var roles = "";
		if (not isNumeric(userId) or userId lte 0) {
			return {};
		}
		roles = users.getUserBlogRoles(trim(arguments.userName), "roleList");
		return {
			"kind": arguments.kind,
			"userId": userId,
			"userName": trim(arguments.userName),
			"roles": roles,
			"capabilities": len(roles) ? users.getCapabilitiesByRole(roles, "capabilityList") : "",
			"tokenId": arguments.tokenId
		};
	}

	public boolean function actorMay(required struct actor, required string capabilities) output="false" hint="Whether the actor has at least one of these capabilities." {
		var capability = "";
		for (capability in listToArray(arguments.capabilities)) {
			if (listFindNoCase(arguments.actor.capabilities ?: "", trim(capability))) {
				return true;
			}
		}
		return false;
	}

	public void function requireCapability(required struct actor, required string capabilities) output="false" hint="Stops with a Galaxie.NotAllowed error unless the actor has one of these capabilities." {
		if (not actorMay(arguments.actor, arguments.capabilities)) {
			throw(type="Galaxie.NotAllowed", message="It needs one of these capabilities: #replace(arguments.capabilities, ",", ", ", "all")#.");
		}
	}
}
