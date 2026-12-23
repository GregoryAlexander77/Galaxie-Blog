<cfprocessingdirective pageencoding="utf-8">
<cfsetting showdebugoutput="false" requesttimeout="60">
<!---
Plugin routes (2026-12-13, ActivityPub plan Stage 0). A plugin may answer public addresses of its own, named as "routes" in its
plugin.json (eg. "/.well-known/webfinger", "/fediverse/*"). The web server's rewrite rules send those addresses here, with the
path in ?p= (route.cfm?p=/fediverse/actor); a test copy without the rules may also be called that way directly. This page finds the
plugin (Plugins.cfc findRoute) and calls its onRequest(request), which gets:

	method      GET, POST...
	path        /fediverse/actor
	query       the query string as a struct, without p
	headers     the request headers, with lower-case names
	body        the body as text (UTF-8), at most 256 KB (a bigger one gets a 413 here)
	bodyBytes   the body exactly as it came, for checking a digest
	remoteIp    the visitor's address
	target      the address as it was asked for, without the host: the blog's folder, the path and the query (/blog/fediverse/inbox)
	rawTarget   the same, as the server saw it (route.cfm?p=... when there was no rewrite)
	plugin      the plugin's PluginContext

and returns { status, contentType, headers, body }: body a string, or a struct or array, which is sent as JSON. Anything a plugin
doesn't claim is "not found". The code in plugins/ itself is still never reachable by its address (Application.cfc stopPluginCode).
--->
<cfscript>
	routePath = trim(url.p ?: "");
	if (not len(routePath)) {
		routePath = reReplaceNoCase(trim(cgi.path_info), "^.*route\.cfm", "");
	}
	routePath = "/" & reReplace(routePath, "^/+", "");
	routeAnswer = { "status": 404, "contentType": "text/plain; charset=utf-8", "headers": {}, "body": (structKeyExists(application, "blog") ? application.blog.t("notFound.plain") : "Not found.") };
	routeTarget = {};
	if (structKeyExists(application, "blog") and structKeyExists(application.blog, "plugins") and len(routePath) le 300
		and reFind("^/[A-Za-z0-9._/@:%+=~-]*$", routePath) and not find("..", routePath)) {
		try {
			application.blog.ensureListeners();
		} catch (any loadError) {}
		routeTarget = application.blog.plugins.findRoute(routePath);
	}
	if (not structIsEmpty(routeTarget) and structKeyExists(routeTarget.instance, "onRequest")) {
		routeData = getHttpRequestData(true);
		routeBytes = routeData.content ?: "";
		if (isBinary(routeBytes)) {
			routeText = len(routeBytes) ? charsetEncode(routeBytes, "utf-8") : "";
		} else {
			routeText = toString(routeBytes);
			routeBytes = charsetDecode(routeText, "utf-8");
		}
		routeHeaders = {};
		for (routeName in routeData.headers) {
			routeHeaders[lCase(routeName)] = isSimpleValue(routeData.headers[routeName]) ? toString(routeData.headers[routeName]) : "";
		}
		routeQuery = duplicate(url);
		structDelete(routeQuery, "p");
		routeQueryString = "";
		for (routeName in listToArray(cgi.query_string, "&")) {
			if (not reFindNoCase("^p=", routeName)) {
				routeQueryString = listAppend(routeQueryString, routeName, "&");
			}
		}
		if (len(cgi.http_x_original_url ?: "")) {
			routeRawTarget = cgi.http_x_original_url;
		} else if (len(cgi.request_uri ?: "")) {
			routeRawTarget = cgi.request_uri;
			// Adobe ColdFusion leaves the query string out of request_uri.
			if (not find("?", routeRawTarget) and len(cgi.query_string)) {
				routeRawTarget &= "?" & cgi.query_string;
			}
		} else {
			routeRawTarget = cgi.script_name & cgi.path_info & (len(cgi.query_string) ? "?" & cgi.query_string : "");
		}
		if (len(routeBytes) gt 262144) {
			routeAnswer = { "status": 413, "contentType": "text/plain; charset=utf-8", "headers": {}, "body": "Too big." };
		} else {
			try {
				routeResult = routeTarget.instance.onRequest({
					"method": uCase(cgi.request_method),
					"path": routePath,
					"query": routeQuery,
					"headers": routeHeaders,
					"body": routeText,
					"bodyBytes": routeBytes,
					"remoteIp": application.blog.getIpAddress(),
					"target": (application.baseUrl ?: "") & routePath & (len(routeQueryString) ? "?" & routeQueryString : ""),
					"rawTarget": routeRawTarget,
					"plugin": routeTarget.context
				});
				if (not isNull(routeResult) and isStruct(routeResult)) {
					structAppend(routeAnswer, routeResult, true);
				}
			} catch (any routeError) {
				cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#routeTarget.name# #routePath#: #routeError.message# #routeError.detail ?: ''#");
				routeAnswer = { "status": 500, "contentType": "text/plain; charset=utf-8", "headers": {}, "body": "Something went wrong." };
			}
		}
	}
	routeStatus = isNumeric(routeAnswer.status) and routeAnswer.status ge 200 and routeAnswer.status le 599 ? int(routeAnswer.status) : 200;
	cfheader(statuscode=routeStatus);
	if (isStruct(routeAnswer.headers ?: "")) {
		for (routeName in routeAnswer.headers) {
			if (reFind("^[A-Za-z0-9-]{1,60}$", routeName) and isSimpleValue(routeAnswer.headers[routeName])) {
				cfheader(name=routeName, value=reReplace(toString(routeAnswer.headers[routeName]), "[\r\n]", " ", "all"));
			}
		}
	}
	routeBody = routeAnswer.body ?: "";
	if (not isSimpleValue(routeBody)) {
		routeBody = serializeJSON(routeBody);
	}
	// The body goes out as bytes with a Content-Length (2026-12-13). Without one, IIS ends an answer to a "Connection: close"
	// request by closing the connection, and Mastodon (Ruby on OpenSSL 3) takes a close without a TLS close_notify as an error
	// ("unexpected eof while reading") and throws the answer away: the account was never found. Apache adds a length itself.
	routeBytes = charsetDecode(toString(routeBody), "utf-8");
	cfheader(name="Content-Length", value=arrayLen(routeBytes));
	routeType = reReplace(toString(routeAnswer.contentType ?: "text/plain; charset=utf-8"), "[\r\n]", "", "all");
	// For HEAD the server itself leaves the body out (Lucee otherwise sets its own, wrong, length).
	cfcontent(type=routeType, variable=routeBytes);
</cfscript>
