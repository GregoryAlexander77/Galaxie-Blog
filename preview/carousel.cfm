<!DOCTYPE html>
<!--- <cfdump var="#URL#" label="url"> --->
<!---<cfsilent>--->
<!--- Extract the carousel. --->
<cfscript>
	param name="URL.galleryId" default="";
	param name="URL.interface" default="";
	param name="URL.carouselId" default="";
</cfscript>
<!--- A whole number only (2026-12-06): any other value is not found, rather than an error in the Error Log. --->
<cfif not reFind("^[0-9]{1,9}$", URL.carouselId)><cfscript>
	cfheader(statuscode="404");
	cfcontent(type="text/plain; charset=utf-8", reset="true");
</cfscript><cfoutput>#application.blog.t("notFound.plain")#</cfoutput><cfabort></cfif>
<cfscript>
	param name="darkTheme" default="false";
	// Set the page
	pageId = 5;
	pageName = "CarouselPreview";
	pageTypeId = 1;
	param name="renderCard" default="true";
	param name="debug" default="false";
	if (URL.interface eq 'postEditor' or URL.interface eq 'card') {
		// The post editor gallery is small
		renderCard = true;
		if (session.isMobile) {
			height = "105px";
			width = "225px";
		} else {
			height = "150px";
			width = "235px";
		}
	} else if (URL.interface eq 'heroBox') {
		// Edit Post's hero box (11-06): the carousel fills the iframe, whatever size the box is, with no frame or shadow of its own.
		renderCard = true;
		height = "100vh";
		width = "100vw";
	} else if (URL.interface eq 'enclosureEditor') {
		renderCard = true;
		if (session.isMobile) {
			height = "147px";
			width = "290px";
		} else {
			height = "534px";
			width = "800px";
		}
	} else if (URL.interface eq 'mediumCard') {
		renderCard = false;
		// Rendering the iframe in a mobile client
		if (session.isMobile) {
			width="100%";
			height="390";
		} else {
			width = "99%";
			height = "610px";
		}
	}
	// Instantiate the Render.cfc. This will be used to build the HTML for the image if the MediaUrl is present in the database.
	RendererObj = createObject("component", application.rendererComponentPath);
</cfscript>
	
<style>
	.carousel-preview {
		position: relative;
		width: <cfoutput>#width#</cfoutput>!important;
		height: <cfoutput>#height#</cfoutput>!important;
		padding: 5px;
		padding-top: 5px;
		padding-left: 5px;
		padding-right: 5px;
		padding-bottom: 5px;
		box-shadow: 0 2px 4px 0 rgba(0, 0, 0, 0.2), 0 4px 8px 0 rgba(0, 0, 0, 0.19);
		overflow: hidden;
		}
	<cfif URL.interface eq 'heroBox'>
	html, body { margin: 0; padding: 0; overflow: hidden; }
	.carousel-preview { padding: 0; box-shadow: none; box-sizing: border-box; }
	</cfif>
</style>

<!--- Get the HTML for this carousel in card mode renderCarousel(carouselId, card, height, width) --->
<cfset carouselHtml = RendererObj.renderCarousel(URL.carouselid,renderCard, width, height )>
	
<html>
    <head>
        <title>Carousel Preview</title>
        <meta http-equiv='Content-Type' content='text/html; charset=utf-8'/>
    </head>
    <body>
	<div class="carousel-preview">
		<cfif debug and CGI.Remote_Addr eq '76.22.103.228'>
			<cfoutput>URL.interface: #URL.interface# renderCard: #renderCard# width: #width# height: #height#</cfoutput>
		</cfif>
		<cfoutput>#carouselHtml#</cfoutput>
	</div>
	
    </body>
</html>