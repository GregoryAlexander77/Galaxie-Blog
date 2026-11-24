/**
 * Reads a route of the blog's API and shows the answer. With no route it lists the routes. The blog's address comes from
 * url=, GALAXIE_URL in .env, or this folder's running CommandBox server; a token from token= or GALAXIE_TOKEN in .env.
 * .
 * {code:bash}
 * galaxie api
 * galaxie api /posts
 * galaxie api "/posts?page=2"
 * galaxie api route=/changes?since=2026-11-01 token=glx_...
 * galaxie api route=/posts url=https://example.com
 * {code}
 */
component {

	property name="helper" inject="GalaxieHelper@galaxie";

	/**
	 * @route The route, eg. /posts or /posts/my-post. The list of routes when left out.
	 * @url The blog's address, eg. https://example.com/blog.
	 * @token An API token (made in the Integrations window).
	 * @directory The blog's folder (this folder when left out).
	 */
	function run(string route = "/", string url = "", string token = "", string directory = "") {
		try {
			helper.refuseDashedValues(arguments);
		} catch (galaxie.option optionError) {
			error(optionError.message);
		}
		var root = helper.findRoot(resolvePath(len(arguments.directory) ? arguments.directory : "."));
		var address = helper.blogUrl(root, arguments.url);
		var answer = {};
		if (not len(address)) {
			error("Which blog? Start this folder's server (box server start), or give url=https://example.com, or put GALAXIE_URL in .env.");
		}
		if (left(arguments.route, 1) neq "/") {
			arguments.route = "/" & arguments.route;
		}
		if (reFindNoCase("^/backup(\?|$)", arguments.route)) {
			error("A backup is a zip, not JSON: use galaxie backup.");
		}
		answer = helper.apiGet(address, arguments.route, helper.apiToken(root, arguments.token));
		if (answer.status eq 0) {
			error(answer.error);
		}
		if (isStruct(answer.json) or isArray(answer.json)) {
			print.line(formatterUtil.formatJson(answer.json));
		} else {
			print.line(answer.text);
		}
		if (answer.status ge 400) {
			setExitCode(1);
		}
	}

}
