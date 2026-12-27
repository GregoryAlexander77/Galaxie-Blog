	<cfsilent>
	<!--- Set the uppy theme. --->
	<cfscript>
		if (darkTheme) {
			uppyTheme = 'dark';
		} else {
			uppyTheme = 'light';
		}
		// Not used yet- Get the kendo primay button color in order to reset the uppy actionBtn--upload color
		primaryButtonColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'accentColor');
		// Set the selectorId so that we know what interface this request is coming from
		selectorId = "font";
	</cfscript>
	</cfsilent>
	<!---<cfoutput>primaryButtonColor: #primaryButtonColor#</cfoutput>--->
	<input type="hidden" name="fontIdList" id="fontIdList" value=""/>
	<p>You may upload png's, .ico's, .webmanifest and .json files to the server.</p>

	<p>Bs sure to copy the HTML that the generator provides for you into the FavIcon HTML text area when you are done.</p> 
    <div id="uppyFavIconUploader"></div>
    <script>
		var uppy = Uppy.Core({
			restrictions : {
				maxFileSize: 8000000, //8mb
				maxNumberOfFiles: 36, // limit 36 files
				allowedFileTypes: ['.png','.ico','.webmanifest','.json'] // only allow web fonts
        	}
		})
		.use(Uppy.Dashboard, {
			theme: '<cfoutput>#uppyTheme#</cfoutput>',
			inline: true,
			target: '#uppyFavIconUploader',
			proudlyDisplayPoweredByUppy: false
		})
		
		<!--- Use XHR and send the media to the server for processing --->
		.use(Uppy.XHRUpload, { endpoint: '<cfoutput>#application.baseUrl#</cfoutput>/api/Themes.cfc?method=uploadFavIcon&csrfToken=<cfoutput>#csrfToken#</cfoutput>', fieldName: 'files', metaFields: [] })
		.on('upload-success', (file, response) => {
			<!--- The server is returning location and mediaId in a json object. We need to extract these. alert(response.status) // HTTP status code alert(response.body.location) // The full path of the file that was just uploaded to the server alert(response.body.mediaId) // The MediaId value saved to the Media table in the database. --->
			
		})
		
		<!--- Events 1) When the dashboard icon is clicked Note: there is no event when the dashboard my device button is clicked. This is a work-around. We are going to use jquery's on click event and put in the class of the button. This is required as the uppy button does not have an id. --->
		$(".uppy-Dashboard-input").on('click', function(event){
			$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait for the file uploader interface to respond.", icon: "k-ext-information" }));
		});
		
		<!--- 2) When a file has been uploaded to uppy --->
		uppy.on('file-added', (file) => {
		  	<!--- Close the wait window that was launched in the calling function. --->
			kendo.ui.ExtWaitDialog.hide();
		})
		
		<!--- 3) When the upload button was pressed --->
		uppy.on('upload', (data) => {
			$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while the files are uploaded.", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-information" }));
		})
		
		<!--- 4) Error handling --->
		uppy.on('upload-error', (file, error, response) => {
			<!--- alert(response.status); Alert the user --->
			$.when(kendo.ui.ExtYesNoDialog.show({ 
				title: "Upload failed",
				message: "The following error was encountered: " + error + ". Do you want to retry the upload?",
				icon: "k-ext-warning",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
				height: "215px"
			})
			).done(function (response) { // If the user clicked 'yes', retry.
				if (response['button'] == 'Yes'){// remember that js is case sensitive.
					<!--- Retry --->
					uppy.retryUpload(file.id);
				}//..if (response['button'] == 'Yes'){
			});	
		})

		<!--- 5) When the upload is complete to the server --->
		uppy.on('complete', (result) => {
			<!--- Close the please wait dialog Use a quick set timeout in order for the data to load. --->
			setTimeout(function() {
				<!--- Close the wait window that was launched in the calling function. --->
				kendo.ui.ExtWaitDialog.hide();
			}, 500);
			<!--- Close the window --->
			jQuery('#favIconUploadWindow').kendoWindow('destroy');
		})
	
    </script>