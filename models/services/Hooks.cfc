/*
	Hooks (2026-11-22): the blog says "this just happened" in one place, so other code can react to it without being written
	into every save function. The services announce an event after a save succeeded; webhooks, the public API's list of changes
	and plugins listen. Design: roadmap steps 5, 8 and 9 (docs/api-public-design-2026-11-22.md).

	Reached as application.blog.hooks. Made by Galaxie.cfc's init, like the other services. The listeners are kept in the
	application scope, not in this component: a reinit makes a new Galaxie.cfc (and so a new Hooks), and a listener added
	once has to last until the blog restarts. clear() removes them all (turning a plugin on or off does); Galaxie.cfc
	ensureListeners, run on every request, adds back the webhooks, the API's change log and the plugins that are on.
	Nothing here is saved to the database.

	Announcing:
		variables.blog.hooks.announce("post.published", { postId: 12 });
	Listening (a closure, or a component and the name of one of its functions; the name "*" gets every event):
		application.blog.hooks.listen("post.published", function (event) { ... });
		application.blog.hooks.listen("post.published", someComponent, "onPostPublished");

	Each listener gets one struct: { name, data, occurred (UTC, ISO 8601) }. A listener that fails is written to the
	galaxieHooks log and skipped; it never stops the save that announced the event, or the other listeners.
	Event names are lower case, "thing.happened". The data holds ids and a few plain values, not whole records, so a listener
	reads what it needs and the shape stays small and fixed.
*/
component displayName="Hooks" output="false" hint="The blog's events: services announce what just happened, other code listens (2026-11-22). Reached as application.blog.hooks." {

	variables.announced = 0;

	public any function init(required any blog hint="Galaxie.cfc (application.blog).") output="false" {
		variables.blog = arguments.blog;
		// Made at each start and reinit, before Galaxie.cfc ensureListeners: drops listeners kept in an older form (see registry).
		try {
			registry();
		} catch (any cfcatch) {}
		return this;
	}

	private struct function registry() output="false" hint="The listeners, in the application scope (see the note at the top)." {
		// 2: listeners can have an id (2026-12-13). Listeners kept before that (a plugin's, once per reinit) are dropped once, and
		// Galaxie.cfc ensureListeners and Plugins.cfc ensureLoaded add them back, each once.
		if (not structKeyExists(application, "galaxieHookListeners") or not structKeyExists(application, "galaxieHookListenersVersion") or application.galaxieHookListenersVersion neq 2) {
			lock name="galaxieHooks_#application.applicationName#" type="exclusive" timeout="5" {
				if (not structKeyExists(application, "galaxieHookListeners") or not structKeyExists(application, "galaxieHookListenersVersion") or application.galaxieHookListenersVersion neq 2) {
					application.galaxieHookListeners = {};
					application.galaxieHookListenersVersion = 2;
					structDelete(application, "galaxieWebhooksListening");
					structDelete(application, "galaxieApiChangesListening");
					structDelete(application, "galaxiePluginsLoaded");
				}
			}
		}
		return application.galaxieHookListeners;
	}

	/**
	 * @hint Adds a listener for an event. handler is a closure or function that takes one struct, or a component with method the name of its function.
	 * id (optional) names the listener: one added again with the same id replaces the old one.
	 */
	public void function listen(required string name, required any handler, string method = "", string id = "") output="false" {
		var key = lcase(trim(arguments.name));
		var listeners = registry();
		var i = 0;
		lock name="galaxieHooks_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(listeners, key)) {
				listeners[key] = [];
			}
			// A listener with an id replaces the one already kept with that id (2026-12-13), so a listener added again (eg. the
			// plugins, loaded again after a reinit) runs once, not once per load.
			if (len(arguments.id)) {
				for (i = arrayLen(listeners[key]); i gte 1; i--) {
					if (structKeyExists(listeners[key][i], "id") and listeners[key][i].id eq arguments.id) {
						arrayDeleteAt(listeners[key], i);
					}
				}
			}
			arrayAppend(listeners[key], { handler: arguments.handler, method: arguments.method, id: arguments.id });
		}
	}

	/**
	 * @hint Tells every listener of this event that it happened. Returns how many listeners ran without an error.
	 */
	public numeric function announce(required string name, struct data = {}) output="false" {
		var key = lcase(trim(arguments.name));
		var event = "";
		var listener = "";
		var ran = 0;
		var copy = [];
		var listeners = registry();
		var hasOwn = structKeyExists(listeners, key) and arrayLen(listeners[key]);
		var hasAll = structKeyExists(listeners, "*") and arrayLen(listeners["*"]);
		if (not hasOwn and not hasAll) {
			return 0;
		}
		event = { "name": key, "data": duplicate(arguments.data), "occurred": dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd'T'HH:nn:ss'Z'"), "actor": actorOfRequest() };
		lock name="galaxieHooks_#application.applicationName#" type="readonly" timeout="5" {
			// This event's own listeners, then the ones that get every event ("*", eg. webhooks).
			copy = [];
			if (hasOwn) {
				arrayAppend(copy, listeners[key], true);
			}
			if (hasAll) {
				arrayAppend(copy, listeners["*"], true);
			}
		}
		for (listener in copy) {
			try {
				if (len(listener.method)) {
					invoke(listener.handler, listener.method, { event: event });
				} else {
					listener.handler(event);
				}
				ran++;
			} catch (any listenerError) {
				try {
					cflog(file="galaxieHooks", type="error", text=(request.galaxieLogSite ?: "") & "A listener of #key# failed: #listenerError.message# #left(listenerError.detail ?: '', 300)#");
				} catch (any logError) {}
			}
		}
		variables.announced++;
		return ran;
	}

	/**
	 * @hint Who made the change being announced (2026-12-11): { kind: "token", tokenId, token, userId, via (api or mcp) } for a change made
	 * with an API token (PublicApi.cfc marks the request), { kind: "user", userId } for someone signed in to the admin site, otherwise
	 * { kind: "system" } (a scheduled release, a visitor's comment, the blog itself).
	 */
	public struct function actorOfRequest() output="false" {
		var userId = 0;
		if (structKeyExists(request, "galaxieApiActor") and isStruct(request.galaxieApiActor)) {
			return duplicate(request.galaxieApiActor);
		}
		try {
			if (isDefined("session.userName") and len(session.userName) and structKeyExists(application, "blog")) {
				userId = val(application.blog.users.getUserIdByUserName(session.userName));
				if (userId) {
					return { "kind": "user", "userId": userId };
				}
			}
		} catch (any cfcatch) {}
		return { "kind": "system" };
	}

	/**
	 * @hint How many listeners each event has (for the admin site and tests).
	 */
	public struct function getListenerCounts() output="false" {
		var counts = {};
		var key = "";
		var listeners = registry();
		for (key in listeners) {
			counts[key] = arrayLen(listeners[key]);
		}
		return counts;
	}

	/**
	 * @hint Removes every listener of one event, or of all events when name is empty (for tests).
	 */
	public void function clear(string name = "") output="false" {
		lock name="galaxieHooks_#application.applicationName#" type="exclusive" timeout="5" {
			if (len(arguments.name)) {
				structDelete(registry(), lcase(trim(arguments.name)));
			} else {
				application.galaxieHookListeners = {};
				// Galaxie.cfc ensureListeners adds them back on the next request.
				structDelete(application, "galaxieWebhooksListening");
				structDelete(application, "galaxieApiChangesListening");
				// The plugins that are on are loaded again too (Plugins.cfc ensureLoaded).
				structDelete(application, "galaxiePluginsLoaded");
			}
		}
	}

}
