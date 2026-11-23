<cfcomponent displayName="GalaxieService" output="true" hint="What the services split out of Galaxie.cfc share (2026-11-22): the same helper objects Galaxie.cfc makes, the blog's settings (the same struct Galaxie.cfc keeps, so a change is seen everywhere) and Galaxie.cfc itself as variables.blog. Every service in this folder extends it and is made by Galaxie.cfc's init.">

	<cfset variables.utils = createObject("component", application.utilsComponentPath)>
	<cfset variables.roles = structNew()>
	<cftry>
		<cfobject component="#application.rendererComponentPath#" name="RendererObj">
		<cfobject component="#application.utilsComponentPath#" name="UtilsObj">
	<cfcatch type="any"></cfcatch>
	</cftry>
	<cfset variables.cfgFile = application.blogIniPath>

	<cffunction name="init" access="public" returntype="any" output="false" hint="Keeps Galaxie.cfc and its settings.">
		<cfargument name="blog" required="true" hint="Galaxie.cfc (application.blog).">
		<cfset variables.blog = arguments.blog>
		<cfset variables.instance = arguments.blog.getInstanceData()>
		<cfreturn this>
	</cffunction>

	<cffunction name="announce" access="package" returntype="void" output="false" hint="Tells application.blog.hooks that something just happened (2026-11-22). Never stops the save that calls it.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="data" type="struct" required="false" default="#structNew()#">
		<cftry>
			<cfif structKeyExists(variables.blog, "hooks")><cfset variables.blog.hooks.announce(arguments.name, arguments.data)></cfif>
			<cfcatch type="any"><cftry><cflog file="galaxieHooks" type="error" text="Announcing #arguments.name# failed: #cfcatch.message#"><cfcatch type="any"></cfcatch></cftry></cfcatch>
		</cftry>
	</cffunction>

</cfcomponent>
