component displayname="InitialInstaller" sessionmanagement="yes" clientmanagement="yes" output="false" {

	this.sessionManagement="yes";
	this.enablerobustexception = true;

	// Create a dummy blog name in session scope
	session.blogName = "default";

	function OnRequestStart() {
		// To get to the settings file, we are first going to get the current base path in the browser, which should be something like 'whateverFolderOrRoot/installer/initial/'. After removing the '/installer/initial' portion of the string, we point to the settings file in 'config/galaxie.ini.cfm' (2026-11-22: it was org/camden/blog/blog.ini.cfm).
		thisBasePath = getBasePath();
		// Get the base site URL by removing the /installer/initial folder from the baseUrl
		sitePath = replaceNoCase(thisBasePath, '/installer/initial', '', 'all');
		blogIniPath = sitePath & 'config/galaxie.ini.cfm';
		// The download doesn't ship the settings file. Make it the way the blog's Application.cfc does (iniFilePath): a copy of an older version's org/camden/blog/blog.ini.cfm, or of config/galaxie.ini.example.cfm.
		if (not fileExists(expandPath(blogIniPath)) and fileExists(expandPath(sitePath & 'config/galaxie.ini.example.cfm'))) {
			lock name="galaxieIniFile_#hash(expandPath(sitePath))#" type="exclusive" timeout="10" {
				if (not fileExists(expandPath(blogIniPath))) {
					if (fileExists(expandPath(sitePath & 'org/camden/blog/blog.ini.cfm'))) {
						cffile(action="copy", source=expandPath(sitePath & 'org/camden/blog/blog.ini.cfm'), destination=expandPath(blogIniPath));
					} else {
						cffile(action="copy", source=expandPath(sitePath & 'config/galaxie.ini.example.cfm'), destination=expandPath(blogIniPath));
					}
				}
			}
		}
		// Abort if the blog is already installed. The settings file is read from its full path on disk (2026-10-20).
		blogInstalled = fileExists(expandPath(blogIniPath)) ? getProfileString(expandPath(blogIniPath), "default", "installed") : "";
		if (isBoolean(blogInstalled) and blogInstalled) {
			cfheader(statuscode="403");
			writeOutput("
			<p>This blog is already installed. 
			If you manually set the application.reinstallIni variable, set it back to false in the Application.cfc in the root directory to false to continue.
			
			Alternatively, you may install the blog again by deleting config/galaxie.ini.cfm (it is made again from config/galaxie.ini.example.cfm), or by setting installed= to nothing in it.
			</p>
			");
			abort;
		}
		// Debugging
		// cfoutput
		// 	getBaseUrl(): #getBasePath()#<br/>
		// 	sitePath: #sitePath#<br/>
		// 	blogIniPath: #blogIniPath#<br/>
		// 	fileExists: #fileExists(expandPath(blogIniPath))#<br/>
		// cfoutput
		// See if we can find the ini file, if not, we abort
		if (fileExists(expandPath(blogIniPath))) {
			application.iniFile = expandPath(blogIniPath);
		} else {
			writeOutput("
			<p>Unfortunately, I had a problem finding your config file. The ini file does not reside at #application.iniFile#.
			Galaxie Blog may be ""stuck"" trying to run the installer. Please contact Gregory Alexander (gregory@gregoryalexander.com) for support.</p>
			");
			abort;
		}
	}

	private string function currentRequestUri() output="false" hint="The path of the page being viewed, ie /blog/index.cfm/privacy (2026-10-31). Adobe ColdFusion and Lucee give it through getPageContext().getRequest().getRequestURI(); BoxLang's page context has no getRequestURI, so there it is made from the CGI scope." {
		try {
			return getPageContext().getRequest().getRequestURI();
		} catch (any cfcatch) {
			return cgi.script_name & cgi.path_info;
		}
	}

	// Helper function to get the base URL. This was found at https://blog.pengoworks.com/index.cfm/2008/5/8/Getting-the-URLweb-folder-path-in-ColdFusion
	public string function getBasePath(any url=currentRequestUri() hint="Defaults to the current path_info", any ext="\.(cfml?.*|html?.*|[^.]+)" hint="Define the regex to find the extension. The default will work in most cases, unless you have really funky urls like: /folder/file.cfm/extra.path/info") output="false" hint="Gets the absolute path to the current web folder." {
		// // trim the path to be safe //
		var sPath = trim(arguments.url);
		// // find the where the filename starts (should be the last wherever the last period (".") is) //
		var sEndDir = reFind("/[^/]+#arguments.ext#$", sPath);
		return left(sPath, sEndDir);
	}
}
