<cfscript>
	app = expandPath("./Application.cfm");
	killswitch = "Installer has been disabled.<" & "cfabort>";
	cffile(action="read", file=app, variable="buffer");
	cffile(action="write", file=app, output="#killswitch# #buffer#");
</cfscript>