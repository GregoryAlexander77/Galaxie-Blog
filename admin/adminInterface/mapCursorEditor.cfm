	<!--- Instantiate the Render.cfc. This will be used to build the HTML for the image if the MediaUrl is present in the database. --->
	<cfscript>
		RendererObj = createObject("component", application.rendererComponentPath);
		// Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
		getPost = application.blog.posts.getPostByPostId(URL.optArgs, true, true);
		// cfdump var="#getPost#"
		// Get the mapId if present.
		mapId = getPost[1]["EnclosureMapId"];
		if (len(mapId)) {
			// Get the map
			getMap = application.blog.media.getMapByMapId(mapId);
			// Get the current video cover URL
			if (len(getMap[1]["CustomMarkerUrl"])) {
				imageUrl = getMap[1]["CustomMarkerUrl"];
			} else {
				imageUrl = application.defaultAzureMapsCursor;
			}
		} else {
			imageUrl = application.defaultAzureMapsCursor;
		}
		imageHtml = RendererObj.renderImage(imageUrl);
		label = "Map Cursor Image";
	</cfscript>
		
	<style>
		.mce-ico.mce-i-fa {
		display: inline-block;
		font: normal normal normal 14px/1 FontAwesome;
		font-size: inherit;
		text-rendering: auto;
		-webkit-font-smoothing: antialiased;
		-moz-osx-font-smoothing: grayscale;
	}
	</style>

	<script>
		function onImageSubmit(){
			<!--- Use a quick set timeout in order for the data to load. --->
			setTimeout(function() {
				<!--- Close this window --->
				jQuery('#cursorImageWindow').kendoWindow('destroy');	
			}, 500);	
		}
	</script>

	<!--- ********************************** Map Cursor Image Editor ******************************** --->
	<cfsilent>
	<cfscript>
		selectorId = "mapCursorEditor";
		if (session.isMobile) {
			editorHeight = "325";
		} else {
			editorHeight = "650";
		}
		// This string is used by the tiny mce editor to handle image uploads
		imageHandlerUrl = application.baseUrl & "/api/Media.cfc?method=uploadImage&mediaProcessType=mapCursor&mediaType=image&mapId=" & mapId & "&selectorId=" & selectorId & "&csrfToken=" & csrfToken;
		contentVar = imageHtml;
		imageMediaIdField = "mapCursorUrl";
		imageClass = "entryImage";
		if (session.isMobile) {
			toolbarString = "undo redo | image | editimage ";
		} else {
			toolbarString = "undo redo | image | editimage";
		}
		includeGallery = false;
		includeVideoUpload = true;
	</cfscript>
	</cfsilent>
	<!--- Include the tinymce js template --->
	<cfinclude template="#application.baseUrl#/includes/templates/js/tinyMce.cfm">

	<form id="enclosureForm" action="#" method="post" data-role="validator">
	<!--- Pass the csrfToken --->
	<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
	<table align="center" class="k-content tableBorder" width="100%" cellpadding="2" cellspacing="0" border="0">
	  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<cfoutput><label>#Label#</label></cfoutput>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<!--- TinyMce container --->
			<div style="position: relative;">
				<textarea id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>"></textarea>
			</div>   
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"><cfoutput><label>#Label#</label></cfoutput></td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- TinyMce container --->
			<div style="position: relative;">
				<textarea id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>"></textarea>
			</div>    
		</td>
	  </tr>
	</cfif>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!--- After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">&nbsp;</td>
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<button id="imageSubmit" name="imageSubmit" class="k-button k-primary" type="button" onClick="onImageSubmit();">Submit</button>
		</td>
	  </tr>
	</table>
	</form>