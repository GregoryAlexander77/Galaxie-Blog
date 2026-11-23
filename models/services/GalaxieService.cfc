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

</cfcomponent>
