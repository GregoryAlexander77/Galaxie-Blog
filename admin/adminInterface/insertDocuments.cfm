<!--- Insert Documents window (window 140, 2026-12-17), opened by the post editor's Insert Documents button and Insert > Documents menu item
(includes/templates/js/tinyMce.cfm). Inserts a placeholder into the post or page:
<div class="galaxieDocuments" data-documents="*">[Documents]</div>, or data-documents="12" for one folder and the folders in it. On the
site, assets/js/documents.js shows each visitor what they may open. The placeholder never names a folder: the post may be read by people who
can't open it. In a feed or an email it becomes a link to the post. --->
<cfscript>
	insertableFolders = [{ "id": "*", "path": "All documents", "who": "" }];
	arrayAppend(insertableFolders, application.blog.getDocuments().folderChoices(), true);
	for (thisFolder in insertableFolders) {
		thisFolder["label"] = thisFolder.path & (len(thisFolder.who) ? " (" & thisFolder.who & ")" : "");
		thisFolder["id"] = "d" & thisFolder.id;
	}
</cfscript>

<script>
	$(document).ready(function() {
		var insertableFolders = <cfoutput>#serializeJson(insertableFolders)#</cfoutput>;
		var insertDocumentsChoice = $("#insertDocumentsChoice").kendoDropDownList({
			dataSource: insertableFolders,
			dataTextField: "label",
			dataValueField: "id",
			filter: "contains"
		}).data("kendoDropDownList");

		$("#insertDocumentsSubmit").on("click", function() {
			var item = insertDocumentsChoice.dataItem();
			var editor = tinymce.activeEditor;
			if (!item || !editor) {
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Choose a folder", message: "Open the post in the editor and choose what to show.", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
				return;
			}
			editor.insertContent('<div class="galaxieDocuments" data-documents="' + String(item.id).replace(/[^0-9*]/g, "") + '">[Documents]</div><p>&nbsp;</p>');
			$('#insertDocumentsWindow').kendoWindow('destroy');
		});
	});
</script>

<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<cfoutput>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
<cfif arrayLen(insertableFolders) eq 1>
	<tr><td colspan="2" class="#blockClass#"><blockquote class="k-notification-info"><p>There are no documents yet.<cfif application.blog.users.windowOpens(139)> <a href="javascript:createAdminInterfaceWindow(139);">Open Documents</a> to make a folder and add some, then open this window again.<cfelse> Someone with Manage Documents can add them.</cfif></p></blockquote></td></tr>
<cfelse>
	<tr><td colspan="2" class="#blockClass#">Shows a list of documents with a search box. Each visitor sees only the ones they may open. Choose one folder (with the folders in it), or all of them. The post shows "[Documents]" while you edit it.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="insertDocumentsChoice">Show:</label></td>
		<td class="#blockClass#"><input id="insertDocumentsChoice" style="width: 95%;"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button id="insertDocumentsSubmit" type="button" class="k-button k-primary">Insert</button></td>
	</tr>
</cfif>
</table>
</cfoutput>
