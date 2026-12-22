<!--- Shared card-grid section renderer - one heading + a horizontal row-wrapping grid of cards (Kendo's .k-card-deck, 3 per row
on desktop, 1 per row on mobile/when the sidebar shows, wrapping to a new row - same mechanism blogContentHtml.cfm's own
condensed post-card grid uses, and the same one Page Collection card-listing already used). Extracted here so the curated/
additive homepage (curatedHomepageContentHtml.cfm) can stack multiple independent sections (Featured Pages, Featured
Collections, Blog Posts) without three near-duplicate templates. .k-card-deck itself does not wrap (flex-wrap: nowrap) -
each row needs its own deck div, which is why this loops in chunks of numColumns rather than one flex container.

Caller sets these local variables before including this file:
	cardGridHeading      - string, the section's <h2> heading
	cardGridItems        - array of {title, description, imageUrl, linkUrl} structs, in the order to render them
	cardGridButtonText   - string, the text on each card's action button (e.g. "View Collection...", "Read More...")
	cardGridFooterLink   - optional {text, url} struct for a link below the grid (e.g. "View All Posts"); omit/empty for none

Each item may also optionally carry a "promoted" boolean (2026-10-01) - when true, the card gets the same
highlightedWidget border + bullhorn-icon treatment renderKendoCardGrid.cfm's own promotedPost logic gives a
promoted post on the plain blog listing (blogContentCss.cfm's .highlightedWidget - a thin border in the theme's
accent color). Only blog-post items have a concept of "promoted" today (curatedHomepageContentHtml.cfm's Blog
Posts section) - Featured Pages/Collections items simply omit the key, which is treated the same as false.

Items may also carry "bylineHtml" (2026-11-01): the author and published date under the title (Renderer.cfc renderCardByline).
Items may also carry "eventHtml" (2026-10-16): an event post's details (Events.cfc renderCardStripHtml), shown under the title;
and "eventOverlayHtml": the event's calendar page, centred over the card's picture. --->
<cfparam name="cardGridFooterLink" default="">

<h2 class="topContent"><cfoutput>#cardGridHeading#</cfoutput></h2>
<cfsilent>
	<!--- Same column logic as blogContentHtml.cfm's condensed card grid: one card per row on mobile or when the sidebar is shown, otherwise 3 across. --->
	<cfscript>
		if (session.isMobile or showSidebar) {
			cardGridNumColumns = 1;
			cardGridCardWidth = "100";
		} else {
			cardGridNumColumns = 3;
			cardGridCardWidth = "31";
		}
		if (not showSidebar) {
			cardGridKCardClass = "k-card-deck";
		} else {
			cardGridKCardClass = "k-card-list";
		}
	</cfscript>
</cfsilent>
<cfloop from="1" to="#ceiling(arrayLen(cardGridItems)/cardGridNumColumns)#" index="cardGridRowIndex">
	<div id="cardContainer" style="width: 100%">
		<div class="<cfoutput>#cardGridKCardClass#</cfoutput>" style="width:100%">
			<cfloop from="1" to="#cardGridNumColumns#" index="cardGridColIndex">
				<cfset cardGridItemIndex = ((cardGridRowIndex - 1) * cardGridNumColumns) + cardGridColIndex>
				<cfif cardGridItemIndex lte arrayLen(cardGridItems)>
					<cfscript>
						cardGridOneItem = cardGridItems[cardGridItemIndex];
						cardGridItemPromoted = structKeyExists(cardGridOneItem, "promoted") and cardGridOneItem.promoted;
						// The author and date at the bottom of the card (2026-11-19, owner), and the whole card opens it.
						cardGridFooterHtml = structKeyExists(cardGridOneItem, "bylineHtml") ? RendererObj.renderCardFooter(cardGridOneItem.bylineHtml) : "";
					</cfscript>
					<div class="k-card galaxieCard<cfif cardGridItemPromoted> highlightedWidget</cfif>" style="width: <cfoutput>#cardGridCardWidth#</cfoutput>%;"<cfoutput>#RendererObj.cardClickAttributes(cardGridOneItem.linkUrl)#</cfoutput>>
						<div class="k-card-body">
							<!--- A label only when the link has just a picture in it (2026-12-06, owner). A carousel or an event sheet puts text in the link, and a label that does not match the text on the screen is an accessibility problem; without one, screen readers read that text. ---><a href="<cfoutput>#cardGridOneItem.linkUrl#</cfoutput>"<cfif not len(cardGridOneItem.mediaHtml) and not (structKeyExists(cardGridOneItem, "eventOverlayHtml") and len(cardGridOneItem.eventOverlayHtml))> aria-label="<cfoutput>#cardGridOneItem.title#</cfoutput>"</cfif>>
								<cfset cardGridOverlay = structKeyExists(cardGridOneItem, "eventOverlayHtml") ? cardGridOneItem.eventOverlayHtml : "">
								<cfif len(cardGridOverlay)><div class="galaxieEventOnPicture"></cfif>
								<!--- Priority: mediaHtml (a ready-to-insert widget, eg. a rendered hero-pool carousel) ->
								imageUrl (plain image) -> suppressImage (NoImageFallbackMode='none', show nothing) ->
								noMedia.png (today's unchanged default). --->
								<!--- Count every card, with or without its own picture: the first two cards load their pictures first (2026-12-06, owner). On a phone both are on the screen, and the second is sometimes the larger. ---><cfscript>
	param name="request.galaxieCardPriority" default="0";
	request.galaxieCardPriority = request.galaxieCardPriority + 1;
</cfscript>
								<cfif len(cardGridOneItem.mediaHtml)>
									<cfoutput>#cardGridOneItem.mediaHtml#</cfoutput>
								<cfelseif len(cardGridOneItem.imageUrl)>
									<!--- The card-sized copy of the picture when there is one (2026-10-31, Image.cfc getCardImageUrl). --->
									<cfscript>
										if (not structKeyExists(request, "galaxieImageObj")) {
											request.galaxieImageObj = createObject("component", application.imageComponentPath);
										}
										thisCardImage = request.galaxieImageObj.getCardImageUrl(cardGridOneItem.imageUrl);
									</cfscript>
									<div class="img-hover-zoom img-hover-brightzoom"><cfscript>
	if (request.galaxieCardPriority lte 2) {
		cardImagePriority = ' fetchpriority="high"';
	} else {
		cardImagePriority = "";
	}
</cfscript><!--- The first three cards (the top row on a computer, the first two on a phone) get a plain picture (2026-12-07, PageSpeed Insights): no fade class or data-src, so the lazy loader (defer.js, run after the page has loaded) leaves it alone. It set the same src again, and Chrome then counted the picture as shown only after the page had loaded, so Largest Contentful Paint waited for every script. Its width and height keep its space while it loads. ---><cfif request.galaxieCardPriority lte 3><cfset cardImageSize = RendererObj.getLocalImageSize(thisCardImage)><img class="k-card-image"<cfoutput>#cardImagePriority#</cfoutput> data-type="image" src="<cfoutput>#thisCardImage#</cfoutput>"<cfif len(cardImageSize.width)> width="<cfoutput>#cardImageSize.width#</cfoutput>" height="<cfoutput>#cardImageSize.height#</cfoutput>"</cfif> alt="<cfoutput>#cardGridOneItem.title#</cfoutput>"><cfelse><img class="fade lazied shown k-card-image"<cfoutput>#cardImagePriority#</cfoutput> data-type="image" data-src="<cfoutput>#thisCardImage#</cfoutput>" alt="<cfoutput>#cardGridOneItem.title#</cfoutput>" data-lazied="IMG" src="<cfoutput>#thisCardImage#</cfoutput>"></cfif></div>
								<cfelseif not cardGridOneItem.suppressImage>
									<div class="img-hover-zoom img-hover-brightzoom"><cfif request.galaxieCardPriority lte 3><img class="k-card-image" data-type="image" src="<cfoutput>#application.baseUrl#</cfoutput>/images/icons/noMedia.png" alt="<cfoutput>#cardGridOneItem.title#</cfoutput>"><cfelse><img class="fade lazied shown k-card-image" data-type="image" data-src="<cfoutput>#application.baseUrl#</cfoutput>/images/icons/noMedia.png" alt="<cfoutput>#cardGridOneItem.title#</cfoutput>" data-lazied="IMG" src="<cfoutput>#application.baseUrl#</cfoutput>/images/icons/noMedia.png"></cfif></div>
								</cfif>
								<cfif len(cardGridOverlay)><cfoutput>#cardGridOverlay#</cfoutput></div></cfif>
							</a>
							<hr class="k-card-separator" />
							<h3 class="k-card-title" style="font-size: 14pt; margin: 10px 0px;"><cfif cardGridItemPromoted>&nbsp;<i class="fa fa-bullhorn" aria-hidden="true" style="font-size: 14pt" title="<cfoutput>#encodeForHtmlAttribute(application.blog.t("cards.announcement"))#</cfoutput>"></i>&nbsp;&nbsp;</cfif><a href="<cfoutput>#cardGridOneItem.linkUrl#</cfoutput>" aria-label="<cfoutput>#cardGridOneItem.title#</cfoutput>"><cfoutput>#cardGridOneItem.title#</cfoutput></a><cfif cardGridOneItem.membersOnly ?: false><i class="fa-solid fa-lock" title="<cfoutput>#encodeForHtmlAttribute(application.blog.t("cards.forMembers"))#</cfoutput>" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("cards.forMembers"))#</cfoutput>" style="font-size: .75em; opacity: .7; margin-left: 6px;"></i></cfif></h3>
							<cfif structKeyExists(cardGridOneItem, "eventHtml") and len(cardGridOneItem.eventHtml)><cfoutput>#cardGridOneItem.eventHtml#</cfoutput></cfif>
							<cfif len(cardGridOneItem.description)>
								<cfif not len(cardGridFooterHtml)><hr class="k-card-separator" /></cfif>
								<span class="blog-content"><cfoutput>#cardGridOneItem.description#</cfoutput></span>
							</cfif>
						</div>
						<cfif len(cardGridFooterHtml)>
						<cfoutput>#cardGridFooterHtml#</cfoutput>
						<cfelse>
						<span class="k-card-action">
							<span class="k-button k-primary" onClick="window.open('<cfoutput>#cardGridOneItem.linkUrl#</cfoutput>')"><cfoutput>#cardGridButtonText#</cfoutput></span>
						</span>
						</cfif>
					</div>
				</cfif>
			</cfloop>
		</div>
	</div>
</cfloop>
<cfif isStruct(cardGridFooterLink) and len(cardGridFooterLink.url)>
	<p style="text-align: center;"><a href="<cfoutput>#cardGridFooterLink.url#</cfoutput>" class="k-button normalFontWeight"><cfoutput>#cardGridFooterLink.text#</cfoutput></a></p>
</cfif>
