<!--- A Page Collection's hero preview (2026-12-09), shared by pageCollectionDetail.cfm (#pcHeroPreview-<id>) and admin/loadPreview.cfm
(previewId=2), so a fresh window and a reload after a save always agree. Takes pcPreviewId and RendererObj. Picture, video, carousel and map
come from the collection's enclosure; otherwise the same preview the Hero window shows for a post with none of those (moving hero, scene,
gradient, animation, cover - Renderer.renderHeroEditorFallback). --->
<cfscript>
	pcPreviewRows = application.blog.pageCollections.getPageCollectionByPageCollectionId(val(pcPreviewId));
	pcPreviewRow = arrayLen(pcPreviewRows) ? pcPreviewRows[1] : {};
	pcPreviewFallback = arrayLen(pcPreviewRows) ? RendererObj.renderHeroEditorFallback(pcPreviewRows) : "";
</cfscript>
<cfoutput>
<cfif not arrayLen(pcPreviewRows)>
	<img src="#application.baseUrl#/assets/images/icons/noMedia.png" alt="">
<cfelseif len(pcPreviewRow["EnclosureCarouselId"] ?: "")>
	#RendererObj.renderCarouselPreview(pcPreviewRow["EnclosureCarouselId"], 'postEditor')#
<cfelseif len(pcPreviewRow["EnclosureMapId"] ?: "")>
	#RendererObj.renderMapPreview(pcPreviewRow["EnclosureMapId"], false)#
<cfelseif left(pcPreviewRow["MediaType"] ?: "", 5) eq 'Video' and len(pcPreviewRow["MediaUrl"] ?: "")>
	#RendererObj.renderEnclosureVideoPreview(postId="", pageCollectionId=val(pcPreviewId), mediaUrl=pcPreviewRow["MediaUrl"], mediaId=pcPreviewRow["MediaId"] ?: "", providerVideoId=pcPreviewRow["ProviderVideoId"] ?: "", posterUrl=pcPreviewRow["MediaVideoCoverUrl"] ?: "", videoCaptionsUrl=pcPreviewRow["MediaVideoVttFileUrl"] ?: "", renderThumbnail=true)#
<cfelseif len(pcPreviewRow["MediaUrl"] ?: "")>
	<!--- Cache-bust: a re-uploaded picture can keep its file name, and the browser would show its cached copy. --->
	<img src="#pcPreviewRow["MediaUrl"]#?v=#getTickCount()#" alt="">
<cfelseif len(trim(pcPreviewFallback))>
	#pcPreviewFallback#
<cfelse>
	<img src="#application.baseUrl#/assets/images/icons/noMedia.png" alt="">
</cfif>
</cfoutput>
