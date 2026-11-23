<cfcomponent displayname="InitialInstaller" sessionmanagement="yes" clientmanagement="yes" output="false">
	<cfset this.sessionManagement="yes"/>
	<cfset this.enablerobustexception = true />
	
	<!--- Create a dummy blog name in session scope --->
	<cfset session.blogName = "default">

	<cffunction name="OnRequestStart"> 

		<!--- To get to the settings file, we are first going to get the current base path in the browser, which should be something like 'whateverFolderOrRoot/installer/initial/'. After removing the '/installer/initial' portion of the string, we point to the settings file in 'config/galaxie.ini.cfm' (2026-11-22: it was org/camden/blog/blog.ini.cfm). --->
		<cfset thisBasePath = getBasePath()>
		<!--- Get the base site URL by removing the /installer/initial folder from the baseUrl --->
		<cfset sitePath = replaceNoCase(thisBasePath, '/installer/initial', '', 'all')>
		<cfset blogIniPath = sitePath & 'config/galaxie.ini.cfm'>
		<!--- The download doesn't ship the settings file. Make it the way the blog's Application.cfc does (iniFilePath): a copy of an older version's org/camden/blog/blog.ini.cfm, or of config/galaxie.ini.example.cfm. --->
		<cfif not fileExists(expandPath(blogIniPath)) and fileExists(expandPath(sitePath & 'config/galaxie.ini.example.cfm'))>
			<cflock name="galaxieIniFile_#hash(expandPath(sitePath))#" type="exclusive" timeout="10">
				<cfif not fileExists(expandPath(blogIniPath))>
					<cfif fileExists(expandPath(sitePath & 'org/camden/blog/blog.ini.cfm'))>
						<cffile action="copy" source="#expandPath(sitePath & 'org/camden/blog/blog.ini.cfm')#" destination="#expandPath(blogIniPath)#">
					<cfelse>
						<cffile action="copy" source="#expandPath(sitePath & 'config/galaxie.ini.example.cfm')#" destination="#expandPath(blogIniPath)#">
					</cfif>
				</cfif>
			</cflock>
		</cfif>
			
		<!--- Abort if the blog is already installed. The settings file is read from its full path on disk (2026-10-20). --->
		<cfset blogInstalled = fileExists(expandPath(blogIniPath)) ? getProfileString(expandPath(blogIniPath), "default", "installed") : "">
		<cfif isBoolean(blogInstalled) and blogInstalled>
			<cfheader statuscode="403">
			<p>This blog is already installed. 
			If you manually set the application.reinstallIni variable, set it back to false in the Application.cfc in the root directory to false to continue.
			
			Alternatively, you may install the blog again by deleting config/galaxie.ini.cfm (it is made again from config/galaxie.ini.example.cfm), or by setting installed= to nothing in it.
			</p>
			<cfabort>
		</cfif>

		<!--- 
		Debugging 
		<cfoutput>
			getBaseUrl(): #getBasePath()#<br/>
			sitePath: #sitePath#<br/>
			blogIniPath: #blogIniPath#<br/>
			fileExists: #fileExists(expandPath(blogIniPath))#<br/>
		</cfoutput>
		--->

		<!--- See if we can find the ini file, if not, we abort --->
		<cfif fileExists(expandPath(blogIniPath))>
			<cfset application.iniFile = expandPath(blogIniPath)>
		<cfelse>

			<cfoutput>
			<p>Unfortunately, I had a problem finding your config file. The ini file does not reside at #application.iniFile#.
			Galaxie Blog may be "stuck" trying to run the installer. Please contact Gregory Alexander (gregory@gregoryalexander.com) for support.</p>
			</cfoutput>
			<cfabort>

		</cfif>

	</cffunction>

	<cffunction name="currentRequestUri" access="private" returntype="string" output="false"
			hint="The path of the page being viewed, ie /blog/index.cfm/privacy (2026-10-31). Adobe ColdFusion and Lucee give it through getPageContext().getRequest().getRequestURI(); BoxLang's page context has no getRequestURI, so there it is made from the CGI scope.">
		<cftry>
			<cfreturn getPageContext().getRequest().getRequestURI()>
			<cfcatch type="any">
				<cfreturn cgi.script_name & cgi.path_info>
			</cfcatch>
		</cftry>
	</cffunction>

	<!--- Helper function to get the base URL. This was found at https://blog.pengoworks.com/index.cfm/2008/5/8/Getting-the-URLweb-folder-path-in-ColdFusion  --->
	<cffunction name="getBasePath" access="public" output="false" returntype="string" hint="Gets the absolute path to the current web folder.">
		<cfargument name="url" required="false" default="#currentRequestUri()#" hint="Defaults to the current path_info" />
		<cfargument name="ext" required="false" default="\.(cfml?.*|html?.*|[^.]+)" hint="Define the regex to find the extension. The default will work in most cases, unless you have really funky urls like: /folder/file.cfm/extra.path/info" />

		<!---// trim the path to be safe //--->
		<cfset var sPath = trim(arguments.url) />
		<!---// find the where the filename starts (should be the last wherever the last period (".") is) //--->
		<cfset var sEndDir = reFind("/[^/]+#arguments.ext#$", sPath) />

		<cfreturn left(sPath, sEndDir) />
	</cffunction>
			
</cfcomponent>


