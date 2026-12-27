<!--- What the services in this folder share (2026-12-09). Each service includes this file at the top of its body instead of extending
a base component: on Adobe ColdFusion 2025 every call with named arguments into a component that extended GalaxieService cost about
0.15 ms more (profiled 2026-12-09: about 16 ms a page), and with the shared code included the calls cost what they did in 5.2. The
code is the same as GalaxieService.cfc had: the helper objects Galaxie.cfc makes, its settings (the same struct, so a change is seen
everywhere), Galaxie.cfc itself as variables.blog, announce() for the hooks, and the acting user (actor) functions. --->
<cfscript>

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
				cflog(file="galaxieHooks", type="error", text=(request.galaxieLogSite ?: "") & "Announcing #arguments.name# failed: #cfcatch.message#");
			} catch (any cfcatch) {
			}
		}
	}

	// TEMPORARY (2026-12-27): until bx-orm lifts its 33-name limit. addToRows and idsOfRows serve the split queries in Posts.cfc,
	// PageCollections.cfc and Themes.cfc. Undo: git revert of this commit.
	private void function addToRows(required array rows hint="Rows of an HQL SELECT new Map (...).", required array extra hint="Rows of a second query, with the same id in them.", required string idKey) output="false" hint="Puts the values of a second query into the rows of the first, by id (2026-12-20). BoxLang's ORM (bx-orm 2.1) reads at most 33 different property names in a whole query (joins, path steps, subqueries, WHERE and ORDER BY included), so the long ones are read in parts. The order of the rows stays the first query's." {
		var byId = {};
		var row = "";
		for (row in arguments.extra) {
			byId["id" & row[arguments.idKey]] = row;
		}
		for (row in arguments.rows) {
			if (structKeyExists(byId, "id" & row[arguments.idKey])) {
				structAppend(row, byId["id" & row[arguments.idKey]], true);
			}
		}
	}

	private string function idsOfRows(required array rows, required string idKey) output="false" hint="The ids of the rows, as a list, for addToRows' second query; empty for more than 1000 (SQL Server takes 2100 parameters at most), and then that query reads every row: addToRows only uses the ones it needs." {
		var ids = [];
		var row = "";
		if (arrayLen(arguments.rows) gt 1000) {
			return "";
		}
		for (row in arguments.rows) {
			arrayAppend(ids, row[arguments.idKey]);
		}
		return arrayToList(ids);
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
</cfscript>
