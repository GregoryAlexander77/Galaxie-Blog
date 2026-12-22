<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<cfprocessingdirective pageencoding="utf-8">
<!---
	The MCP endpoint (2026-12-10): Claude and other assistants connect here with an API token (Authorization: Bearer glx_...).
	The work is in models/services/Mcp.cfc; this page only passes the request on and writes the answer.
--->
<cfscript>
	mcpRequest = getHttpRequestData(true);
	mcpContent = mcpRequest.content ?: "";
	mcpContent = isBinary(mcpContent) ? charsetEncode(mcpContent, "utf-8") : toString(mcpContent);
	try {
		mcpAnswer = createObject("component", application.modelsComponentPath & ".services.Mcp").init().answer(method = uCase(cgi.request_method), headers = mcpRequest.headers, content = mcpContent);
	} catch (any cfcatch) {
		cflog(file="galaxieApi", type="error", text=(request.galaxieLogSite ?: "") & "MCP: #cfcatch.message#");
		mcpAnswer = { "status": 500, "headers": { "Cache-Control": "no-store", "Content-Type": "application/json" }, "body": { "jsonrpc": "2.0", "id": javaCast("null", ""), "error": { "code": -32603, "message": "The blog couldn't answer. Try again in a minute." } } };
	}
	cfheader(statuscode=mcpAnswer.status);
	for (mcpHeader in mcpAnswer.headers) {
		if (mcpHeader neq "Content-Type") {
			cfheader(name=mcpHeader, value=mcpAnswer.headers[mcpHeader]);
		}
	}
	if (structIsEmpty(mcpAnswer.body)) {
		cfcontent(reset="true");
		abort;
	}
	cfcontent(reset="true", type="application/json; charset=utf-8");
</cfscript>
<cfoutput>#serializeJSON(mcpAnswer.body)#</cfoutput>
