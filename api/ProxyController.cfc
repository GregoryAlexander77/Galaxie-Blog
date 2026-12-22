component displayName="ProxyController" extends="ApiBase" output="false" hint="The old address of everything the browser called (2026-11-22). Its functions moved to one component per area in api/ (Posts.cfc, Comments.cfc, Members.cfc ...). Galaxie's own pages call those directly; this one only passes on a call that still comes here (a page cached before the update, or code someone added to a post) to the component that has it, and notes it in the galaxieApiForward log. Kept for one version." {

	/* A call to a function that isn't here. Passes it on when one of the api/ components has a remote function by that
	name, the same way the browser would have called it there, and writes the answer the way that function would. */
	remote any function onMissingMethod(string missingMethodName = "", struct missingMethodArguments = {}) output="true" {
		var methodName = arguments.missingMethodName;
		var area = "";
		var target = "";
		var result = "";
		var returnFormat = "";
		var methodMap = getApiMethodMap();

		if (not structKeyExists(methodMap, methodName)) {
			cfheader(statuscode="404");
			cfcontent(reset="true");
			abort;
		}
		area = methodMap[methodName].area;
		returnFormat = structKeyExists(url, "returnFormat") and len(url.returnFormat) ? url.returnFormat : methodMap[methodName].returnFormat;
		try {
			cflog(file="galaxieApiForward", type="information", text=(request.galaxieLogSite ?: "") & "#methodName# -> api/#area#.cfc (from #left(cgi.http_referer, 200)#)");
		} catch (any cfcatch) {}

		// Anything the function writes itself (a CSV download, a page part) is kept: the reset comes first.
		cfcontent(reset="true");
		target = createObject("component", application.apiComponentPath & "." & area);
		result = invoke(target, methodName, arguments.missingMethodArguments);

		if (isNull(result)) {
			abort;
		}
		if (returnFormat eq "plain") {
			writeOutput(isSimpleValue(result) ? result : serializeJSON(result));
		} else if (returnFormat eq "wddx") {
			cfwddx(action="cfml2wddx", input=result, output="local.packet");
			writeOutput(local.packet);
		} else if (isSimpleValue(result) and not structKeyExists(server, "lucee")) {
			// Adobe ColdFusion sends text a function made itself (most of them serialize their own answer) as it is;
			// Lucee encodes it as a JSON string, so on Lucee it goes through serializeJSON below like everything else.
			writeOutput(result);
		} else {
			cfcontent(type="application/json; charset=utf-8");
			writeOutput(serializeJSON(result, structKeyExists(url, "queryFormat") and url.queryFormat eq "column"));
		}
		abort;
	}

	private struct function getApiMethodMap() output="false" hint="Which api/ component has each remote function, made once per start of the blog." {
		var areas = "Posts,Comments,Members,Visitors,Bookings,Events,Forms,Shop,Media,Themes,Users,SignIn,Settings";
		var map = {};
		var areaName = "";
		var meta = "";
		var fn = "";
		if (structKeyExists(application, "apiMethodMap")) {
			return application.apiMethodMap;
		}
		for (areaName in listToArray(areas)) {
			meta = getComponentMetadata(application.apiComponentPath & "." & areaName);
			if (structKeyExists(meta, "functions")) {
				for (fn in meta.functions) {
					if (structKeyExists(fn, "access") and fn.access eq "remote") {
						map[fn.name] = { area: areaName, returnFormat: structKeyExists(fn, "returnFormat") ? lcase(fn.returnFormat) : "wddx" };
					}
				}
			}
		}
		application.apiMethodMap = map;
		return map;
	}

}
