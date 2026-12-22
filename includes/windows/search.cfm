
<!---
	Name         : search.cfm
	Author       : Raymond Camden / Gregory Alexander
	Created      : February 9, 2007
	Last Updated : December 1 2018
	History      : Wholesale changes to the UI by Gregory
	Purpose		 : Search Logic
	Note		 : This will incorporate a Kendo grid in the next version so I did not make any effort to paginate the form. I am trying to get out the basic version using Kendo's open source package (which does not include a grid) asap.
--->

<!--- allow for /xxx shortcut --->
<cfscript>
	if (cgi.path_info is not "/search.cfm") {
		searchAlias = listLast(cgi.path_info, "/");
	} else {
		searchAlias = "";
	}
	if (structKeyExists(url, "search")) {
		form.search = url.search;
	}
	if (structKeyExists(url, "category")) {
		form.category = url.category;
	}
	param name="url.start" default="1";
	param name="form.search" default=searchAlias;
	param name="form.category" default="";
	// Trim our search field.
	form.search = left(encodeForHTML(trim(form.search)),255);
	// Get the categories
	getCategories = application.blog.categories.getCategories();
	// 2026-11-22: a search with getEntries was here, from BlogCFC. That function no longer exists and nothing showed its results
	// (the Search Results window, searchResults.cfm, does the search), so opening this window with ?search= in the address
	// gave an error. Removed.
	title = "Search";
</cfscript>
	
<script>
	
	<!--- Function to allow the user to hit the enter key to submit a search request. --->
	(function() {
        var submitSearch = document.getElementById('siteSearchField');
		<!--- Create a listener. --->
        submitSearch.addEventListener('keypress', function(event) {
            <!--- If the enter key was pressed.... --->
			if (event.keyCode == 13) {
				<!--- Prevent the default action for safety. --->
                event.preventDefault();
				<!--- Use the on click event of the search button. --->
                document.getElementById('searchSubmit').click();
            }
        });//..submitSearch.addEventListener('keypress', function(event) {
    }());//..(function() {
	
	<!--- Invoked when the submit button is clicked. Instead of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event. --->
	var searchTermSubmit = $('#searchSubmit');
	searchTermSubmit.on('click', function(e){      
		<!--- Prevent any other action. --->
		e.preventDefault();     
		<!--- Call the validator if the form is not valid. --->
		if (searchFormValidator.validate()) {
			<!--- submit the form. Note: when testing the ui validator, comment out the post line below. It will only validate and not actually do anything when you post. alert('posting'); --->
			postSearchTerm();
		} else {//..if (addCommentFormValidator.validate()) {
			<!--- Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension. --->
			$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('form.thereAreErrors'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('search.termRequiredFix'))#"</cfoutput>, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "140px" }) // or k-ext-error, k-ext-question
				).done(function () {
				<!--- Do nothing --->
			});//..$.when(kendo.ui.ExtAlertDialog.show...
		}//..if (addCommentFormValidator.validate()) {
	});//..addCommentSubmit.on('click', function(e){ 
	
	function postSearchTerm(){
		<!--- Get the value of the forms --->
		var searchTerm = $( "#siteSearchField" ).val();
		var category = $( "#category" ).val();
		var startRow = $( "#startRow" ).val();

		<!--- Open the plese wait window. Note: the ExtWaitDialog's are mine and not a part of the Kendo official library. I designed them as I prefer my own dialog design over Kendo's dialog offerings. --->
		$.when(kendo.ui.ExtWaitDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('search.wait'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('search.searching'))#"</cfoutput>, icon: "k-ext-information" }));
		<!--- Use a quick set timeout in order for the data to load. --->
		setTimeout(function() {
			<!--- Close the wait window that was launched in the calling function. --->
			kendo.ui.ExtWaitDialog.hide();
		}, 500);
		<!--- Get a reference to the add comment window --->
		var searchWindow = $("#searchWindow").data("kendoWindow");
		<!--- Close the add comment window --->
		searchWindow.close();

		<!--- Use a quick set timeout in order for the window to load --->
		setTimeout(function() {
			<!--- Open the search results window. This script is on the index.cfm template --->
			createSearchResultWindow(searchTerm, category, startRow);
		}, 500);
		<!--- Return false in order to prevent any potential redirection. --->
		return false;
	}//..function postSearchTerm(){

	$(document).ready(function() {
		
		<!--- create MultiSelect from select HTML element --->
        var categoryMultiselect = $("#category").kendoMultiSelect().data("kendoMultiSelect");
		
		<!--- Validation !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. Also data attributes that are dash separated become camel cased when retrieved using jQuery. --->
		searchFormValidator = $("#search").kendoValidator({
			<!--- Set up custom validation rules --->
			rules: {
				<!--- Search term Name of custom rule. This can be any name, but I typically put the name of the field and a verb to indicate what I am enforcing ('nameIsRequired'). Note: if you just want to check to see if something was entered you can specify 'required' in the form element. --->
				searchTermRequired:
				function(input){
					<!--- Trigger by the input name and set up the logic that must be enforced. Note: you can make the logic as long as you want, but I typically apply a new rule for every discreet thing that I want to enforce in order to specify a unique message. The choice is up to you. --->
					if (input.is("[id='siteSearchField']") && $.trim(input.val()).length < 3 ){
						<!--- Display an error on the page. The input.attr should be 'data-' + name of custom rule + 'Required-msg'. This will embed the custom message in the data-required-msg field on the form when there are errors. You can spedify as many rules as you want to on the form in order to show several messages at once. Remember that the data attributes that are dash separated become camel cased when retrieved using jQuery. For example, the string 'data-commenterNameRequired-msg' will be inserted into the following attribute: 'data-required-msg'. I am not sure why the rule name is inserted into this data-attr, but it is, and can be confusing at first. --->
						input.attr("data-searchTermRequired-msg", <cfoutput>"#encodeForJavaScript(application.blog.t('search.termRequired'))#"</cfoutput>);
						<!--- Focus on the current element --->
						$( "#siteSearchField" ).focus();
						<!--- Abort processing the next rule. --->
						return false;
					} 
					<!--- Continue processing to the next rule. --->
					return true;
				}//..function(input){
			},//..searchTermRequired: 
		}).data("kendoValidator");
		
	});//..document.ready

</script>

<form id="search" name="search" action="#" method="post">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="3" cellspacing="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<input type="hidden" id="startRow" name="startRow" value="0"/>
	<tr height="30px">
		<td align="right" class="k-content"><label for="siteSearchField"><cfoutput>#application.blog.t("search.term")#</cfoutput></label></td>
		<td align="left" class="k-content">
			<input id="siteSearchField" name="siteSearchField" class="k-textbox" style="width:<cfif session.isMobile>80%<cfelse>75%;</cfif>" required data-required-msg="<cfoutput>#encodeForHtmlAttribute(application.blog.t("search.enterTerm"))#</cfoutput>"/>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border k-content"></td></tr>
	<tr>
		<td colspan="2" class="k-content"><cfoutput>#application.blog.t("search.pickMany")#</cfoutput></td>
	</tr>
	<tr height="2px">
		<td align="left" valign="top" colspan="2" class="border k-content"></td>
	</tr>
	<tr height="30%">
		<td align="right" class="k-content"><label for="category"><cfoutput>#application.blog.t("search.category")#</cfoutput></label></td>
		<td align="left" class="k-content">
		<select id="category" name="category" multiple="multiple" style="width:85%;" data-placeholder="<cfoutput>#encodeForHtmlAttribute(application.blog.t("search.selectCategories"))#</cfoutput>">
			<option value="all" <cfif form.category is "">selected="selected"</cfif>><cfoutput>#application.blog.t("search.allCategories")#</cfoutput></option>
			<!--- Loop through the array --->
			<cfloop from="1" to="#arrayLen(getCategories)#" index="i"><cfoutput>
			<option value="#getCategories[i]['CategoryId']#" <cfif form.category is getCategories[i]['CategoryId']>selected="selected"</cfif>>#getCategories[i]["Category"]#</option>
			</cfoutput></cfloop>
		</select>		
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border k-content"></td></tr>
	<tr>
		<td class="k-content"></td>
		<td class="k-content"><input type="button" id="searchSubmit" name="searchSubmit" value="<cfoutput>#encodeForHtmlAttribute(application.blog.t("search.button"))#</cfoutput>" class="k-button k-primary" style="width: <cfif session.isMobile>115px<cfelse>85px</cfif>" /></td>
	</tr>
</table>
</form>

