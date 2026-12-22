<cfprocessingdirective pageencoding="utf-8">
<cfsetting showdebugoutput="false" requesttimeout="60">
<!---
Where the servers' agents ask for jobs (multi-site management, 2026-12-22; models/services/SitesWatch.cfc, "Agents and remote jobs").
galaxie-release agent calls it every minute with its own agent token (Authorization: Bearer gxa_...), made in the Sites window.
Plain text, one answer per line, so the bash and PowerShell agents need nothing to read JSON:
	op=hello   (POST sites: one line per site, name|url|channel|order|release|remote)   -> ok
	op=jobs                                                                          -> job <tab> id <tab> site <tab> action <tab> tag, one per line
	op=start   (POST id)                                                             -> ok, or gone when the job isn't waiting any more
	op=result  (POST id, rc, output)                                                 -> ok
Only with sitesPage=yes in config/galaxie.ini.cfm. A wrong or missing token gets 401 and nothing else.
--->
<cfscript>
	sitesAgentCode = 200;
	sitesAgentText = "";
	try {
		sitesAgentObj = createObject("component", application.modelsComponentPath & ".services.SitesWatch").init();
		sitesAgentHeaders = getHttpRequestData(false).headers;
		sitesAgentAuth = structKeyExists(sitesAgentHeaders, "Authorization") ? trim(sitesAgentHeaders["Authorization"]) : "";
		sitesAgent = (sitesAgentObj.enabled() and reFindNoCase("^Bearer\s+", sitesAgentAuth)) ? sitesAgentObj.findAgent(trim(reReplaceNoCase(sitesAgentAuth, "^Bearer\s+", ""))) : {};
		sitesAgentOp = structKeyExists(url, "op") ? url.op : (structKeyExists(form, "op") ? form.op : "");
		if (structIsEmpty(sitesAgent)) {
			sitesAgentCode = 401;
			sitesAgentText = "unknown agent";
		} else if (sitesAgentOp eq "hello" and cgi.request_method eq "POST") {
			sitesAgentObj.agentHello(sitesAgent, left(form.sites ?: "", 20000), cgi.remote_addr);
			sitesAgentText = "ok";
		} else if (sitesAgentOp eq "jobs") {
			sitesAgentText = sitesAgentObj.agentJobs(sitesAgent);
		} else if (sitesAgentOp eq "start" and cgi.request_method eq "POST") {
			sitesAgentText = sitesAgentObj.agentJobStart(sitesAgent, reReplace(form.id ?: "", "[^a-z0-9]", "", "all")) ? "ok" : "gone";
		} else if (sitesAgentOp eq "result" and cgi.request_method eq "POST") {
			sitesAgentObj.agentJobResult(sitesAgent, reReplace(form.id ?: "", "[^a-z0-9]", "", "all"), reReplace(structKeyExists(form, "rc") ? form.rc : "1", "[^0-9]", "", "all"), structKeyExists(form, "output") ? form.output : "");   // not ?:, which on ColdFusion turns an rc of 0 into 1
			sitesAgentText = "ok";
		} else {
			sitesAgentCode = 400;
			sitesAgentText = "op is hello, jobs, start or result";
		}
	} catch (any e) {
		sitesAgentCode = 500;
		sitesAgentText = "error";
		cflog(file = "galaxieBlogErrors", type = "error", text = (request.galaxieLogSite ?: "") & "Sites agent call: #e.message#");
	}
	cfheader(statuscode = sitesAgentCode);
	cfheader(name = "Cache-Control", value = "no-store");
	cfcontent(reset = "true", type = "text/plain; charset=utf-8");
	writeOutput(sitesAgentText);
</cfscript>
