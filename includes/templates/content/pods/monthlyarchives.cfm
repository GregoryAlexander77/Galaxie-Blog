<cfsilent>
<cfprocessingdirective pageencoding="utf-8">
<!---
	Name         : monthlyarchives.cfm
	Author       : Rob Brooks-Bilson / Gregory Alexander
	Created      : December 5, 2005
	Last Updated : December 14 2018 (Gregory added the Kendo UI)
	History      : initial creation (rbb: 12/05/2005)
	               removed dbo, {fn} references for MySQL compat (rbb: 12/07/2005)
				   Moved query to blog.cfc method (rbb: 08/08/2010)
	Purpose		 : Displays monthly archives	
--->
	
<!--- 
********* Content template common logic *********
Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
<cfscript>
	thisTemplate = "monthlyArchivesPod";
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
	// get the last 5 years by default. If you want all months/years, remove the param
	getMonthlyArchives = application.blog.posts.getArchives(archiveYears=5);
</cfscript>

</cfsilent>
<cfif displayContentOutputData>
	<!--- Include the custom user defined content from the database --->
	<cfoutput>#contentOutputData#</cfoutput>
<cfelse>
	<table align="center" class="k-content fixedPodTable" width="100%" cellpadding="0" cellspacing="0">
	<cfif not arrayLen(getMonthlyArchives)>
		<tr><td><cfoutput>#application.blog.t("pods.noMonthlyArchives")#</cfoutput></td></tr>
	</cfif>
	<!--- Loop through the month archives ORM object. --->
	<cfloop from="1" to="#arrayLen(getMonthlyArchives)#" index="i">
		<cfsilent>
		<!--- Extract the values from the array. --->
		<cfscript>
			previousMonths = getMonthlyArchives[i]["PreviousMonths"];
			previousYears = getMonthlyArchives[i]["PreviousYears"];
			entryCount = getMonthlyArchives[i]["EntryCount"];
		</cfscript>
		</cfsilent>
		<tr class="<cfoutput>#iif(i MOD 2,DE('k-content'),DE('k-alt'))#</cfoutput>">
			<!---Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
			We will create a border between the rows if the current row is not the first row. --->
			<cfif i eq 1>
				<td>
			<cfelse>
				<td align="left" class="border" height="20px">
			</cfif>
			<cfoutput>
			<!--- "/" before "?" (2026-11-17): without it, on a blog at the root of its domain the link was relative and pointed at the current page with the month added (Application.cfc moveMonthArchiveToHome). --->
			<a href="#thisUrl#/?mode=month&amp;month=#previousMonths#&amp;year=#previousYears#" aria-label="#encodeForHtmlAttribute(application.blog.formatPageMonthYear(createDate(previousYears, previousMonths, 1)))# (#entryCount#)" <cfif darkTheme>style="color:whitesmoke"</cfif>>#encodeForHtml(application.blog.formatPageMonthYear(createDate(previousYears, previousMonths, 1)))# (#entryCount#)</a>
			</cfoutput>
			</td>
		</tr>	
	</cfloop>
	</table>
</cfif>
<br/>