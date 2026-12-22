<cfprocessingdirective pageencoding="utf-8">
<cfsilent>
<!--- 
********* Content template common logic *********
Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
<cfscript>
	thisTemplate = "categoriesPod";
	// The following logic does not need to be modified and will work with most of the content output templates
	// Reset our display content output var
	displayContentOutputData = false;
	// This template drives the navigation menu and is a unordered HTML list. This template uses the getContentOutputData function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists
	cfinvoke(component=application.blog.themes, method="getContentOutputData", returnvariable="contentOutputData") {
		cfinvokeargument(name="contentTemplate", value=thisTemplate);
		cfinvokeargument(name="isMobile", value=session.isMobile);
		if (isDefined("URL.optArgs") and len(URL.optArgs)) {
			cfinvokeargument(name="themeRef", value=URL.optArgs);
		}
	}
	// Determine if we should display the data or use the default HTML
	if (len(contentOutputData)) {
		displayContentOutputData = true;
	}
	// ********* End content template logic *********
	categories = application.blog.categories.getCategories(parentCategory=1);
</cfscript>
	
</cfsilent>
<cfif displayContentOutputData>
	<!--- Include the custom user defined content from the database --->
	<cfoutput>#contentOutputData#</cfoutput>
<cfelse>
	
	<table align="center" class="k-content fixedPodTable" width="100%" cellpadding="0" cellspacing="0">
	<cfif not arrayLen(categories)>
		<tr><td><cfoutput>#application.blog.t("pods.noCategoryArchives")#</cfoutput></td></tr>
	</cfif>
	<cfloop from="1" to="#arrayLen(categories)#" index="i">
		<cfsilent>
			<cfscript>
				try {
					// Extract the values from the category array
					categoryId = categories[i]["CategoryId"];
					categoryUuid = categories[i]["CategoryUuid"];
					category = categories[i]["Category"];
					categoryPostCount = categories[i]["PostCount"];
					categoryLink = #application.blog.makeCategoryLink(categoryId)#;
					param name="categoryRowCount" default="1";
				} catch (any cfcatch) {
					error = 'Error trying to render Archive Pod';
				}
			</cfscript>
		</cfsilent>
		<cfoutput>
	<cfif isNumeric(categoryPostCount) and categoryPostCount gt 0>
		<tr class="#iif(categoryRowCount MOD 2,DE('k-content'),DE('k-alt'))#">
			<!--- Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
			We will create a border between the rows if the current row is not the first row. --->
			<cfif i eq 1>
				<td>
			<cfelse>
				<td align="left" class="border" height="20px">
			</cfif>
			<a href="#categoryLink#" title="#category# RSS" <cfif darkTheme>style="color:whitesmoke"</cfif>>#category# (#categoryPostCount#)</a> [<a href="#application.baseUrl#/rss.cfm?mode=full&amp;mode2=cat&amp;catid=#categoryId#" rel="noindex,nofollow" <cfif darkTheme>style="color:whitesmoke"</cfif>>RSS</a>]
			</td>
		</tr>
		<!--- Increment our counter --->
		<cfset categoryRowCount = categoryRowCount + 1>
	</cfif><!---<cfif isNumeric(categoryPostCount) and categoryPostCount gt 0>--->
		</cfoutput>
	</cfloop>
	</table>
	<br/>
</cfif>