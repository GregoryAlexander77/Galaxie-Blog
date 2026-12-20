component displayName="Heroes" output="false" hint="The hero's write side for everything that has a hero: posts and pages, and Page Collections (2026-12-09, owner: every hero editor works like the post's, through one pipeline). Reached as application.blog.heroes. What a hero is (the read side) stays in models/Hero.cfc (application.blog.getHeroes()), which reads a collection's row the same way it reads a post's." {
	// What every service shares (galaxieServiceShared.cfm): init(blog), variables.blog.
	include "galaxieServiceShared.cfm";

	/*
		An owner is what a hero belongs to: { type, id }. type is post (a post or a page) or pageCollection. Every save here takes the
		owner and does the same thing to either: the columns have the same names on Post and PageCollection (PageCollection.cfc). What
		differs is kept in getOwnerConfig(): the entity, what to call it, which caches to clear, the alias of its own moving hero, and
		where that moving hero is named (a post's header, a collection's HeroScene).

		The admin windows tell the server which owner they edit with postId, or with pageCollectionId for a collection (api/Posts.cfc
		heroOwnerFromArguments), and the server answers both the same way.
	*/

	public struct function getOwnerConfig(required string ownerType) output="false" hint="What differs between the kinds of owner: { type, entity, idName (the id argument the admin windows send), noun (post, collection), movingHeroPrefix (its own moving hero's scene alias, before the id), features (a list of what its Hero window offers) }. An unknown type throws GalaxieBlog.Hero." {
		switch (arguments.ownerType) {
			case "post":
			case "":
				return { "type": "post", "entity": "Post", "idName": "postId", "noun": "post", "movingHeroPrefix": "post-hero-",
					"features": "picture,video,carousel,map,gradient,animation,cover,movingHero,heroText,heroStyle,removeHero,status,editPicture,webVtt,videoCover" };
			case "pageCollection":
				// A collection's video has no captions or cover window yet (they are made for a post's video); everything else is the post's.
				return { "type": "pageCollection", "entity": "PageCollection", "idName": "pageCollectionId", "noun": "collection", "movingHeroPrefix": "collection-hero-",
					"features": "picture,video,carousel,map,gradient,animation,cover,movingHero,heroText,heroStyle,removeHero,status,editPicture" };
		}
		throw(type="GalaxieBlog.Hero", message="Unknown hero owner: #arguments.ownerType#");
	}

	public struct function getOwner(string ownerType="post", any ownerId="0") output="false" hint="The owner { type, id } plus its config (getOwnerConfig). id is a whole number; 0 when it wasn't one." {
		var owner = duplicate(getOwnerConfig(arguments.ownerType));
		owner["id"] = isValid("integer", arguments.ownerId) ? val(arguments.ownerId) : 0;
		return owner;
	}

	public struct function ownerFromRequest(struct args=structNew()) output="false" hint="The owner an admin window or API call names: pageCollectionId when it has one, else postId; or entityType (pageCollection) with optArgs, as the windows opened with createAdminInterfaceWindow have it." {
		var a = arguments.args;
		if (structKeyExists(a, "pageCollectionId") and isValid("integer", a.pageCollectionId) and val(a.pageCollectionId) gt 0) {
			return getOwner("pageCollection", a.pageCollectionId);
		}
		// The Hero window (13) is opened with otherArgs; the windows it opens get entityType (blogJsContent.cfm createAdminInterfaceWindow).
		if (((structKeyExists(a, "entityType") and a.entityType eq "pageCollection") or (structKeyExists(a, "otherArgs") and a.otherArgs eq "pageCollection")) and structKeyExists(a, "optArgs")) {
			return getOwner("pageCollection", a.optArgs);
		}
		if (structKeyExists(a, "postId")) {
			return getOwner("post", a.postId);
		}
		return getOwner("post", structKeyExists(a, "optArgs") ? a.optArgs : 0);
	}

	public array function getHeroRows(required struct owner) output="false" hint="The owner's row, in an array as getPostByPostId returns it: a post's from getPostByPostId (pending and removed ones too), a collection's from getPageCollectionByPageCollectionId, which has the same column names and OwnerType/OwnerId. Every row has OwnerType and OwnerId. Empty when there is no such owner." {
		var rows = [];
		if (arguments.owner.type eq "pageCollection") {
			rows = variables.blog.pageCollections.getPageCollectionByPageCollectionId(arguments.owner.id);
		} else {
			rows = variables.blog.posts.getPostByPostId(arguments.owner.id, true, true);
			if (arrayLen(rows)) {
				rows[1]["OwnerType"] = "post";
				rows[1]["OwnerId"] = rows[1]["PostId"];
			}
		}
		return rows;
	}

	public any function loadEntity(required struct owner) output="false" hint="The owner's ORM entity (Post or PageCollection). Throws GalaxieBlog.Hero when it no longer exists." {
		var entity = entityLoadByPK(arguments.owner.entity, arguments.owner.id);
		if (isNull(entity)) {
			throw(type="GalaxieBlog.Hero", message="This #arguments.owner.noun# no longer exists.");
		}
		return entity;
	}

	public string function getMovingHeroAlias(required struct owner) output="false" hint="The scene alias of the owner's own moving hero: post-hero-{id} or collection-hero-{id}." {
		return arguments.owner.movingHeroPrefix & arguments.owner.id;
	}

	public string function getOwnerScene(required struct owner) output="false" hint="The alias of the scene the owner shows (its moving hero or, for a post, a full-page scene), or an empty string." {
		var entity = "";
		if (arguments.owner.type eq "pageCollection") {
			entity = entityLoadByPK("PageCollection", arguments.owner.id);
			return isNull(entity) ? "" : trim(entity.getHeroScene() ?: "");
		}
		return application.blog.getScenes().getPostScene(arguments.owner.id);
	}

	public struct function getOwnerSceneStill(required struct owner) output="false" hint="The scene the owner shows as a still for previews (Scenes.cfc getSceneStill): sceneId (0 for none), name, isMovingHero, art." {
		if (arguments.owner.type eq "post") {
			return application.blog.getScenes().getPostSceneStill(arguments.owner.id);
		}
		return application.blog.getScenes().getSceneStill(getOwnerScene(arguments.owner), getMovingHeroAlias(arguments.owner));
	}

	public struct function getOwnerHeroParallax(required struct owner) output="false" hint="The owner's moving hero for the admin windows (Scenes.cfc getHeroParallax): { active, starter, heading, line, align, ... }." {
		return application.blog.getScenes().getHeroParallax(getOwnerScene(arguments.owner), getMovingHeroAlias(arguments.owner));
	}

	public void function setOwnerScene(required struct owner, required string alias) output="false" hint="Shows a scene as the owner's hero, or none with an empty alias: a post's header directive (Scenes.setPostScene), a collection's HeroScene." {
		var entity = "";
		var sceneAlias = trim(arguments.alias);
		if (arguments.owner.type neq "pageCollection") {
			application.blog.getScenes().setPostScene(arguments.owner.id, sceneAlias);
			return;
		}
		if (len(sceneAlias) and not (reFind("^[A-Za-z0-9_-]{1,80}$", sceneAlias) and application.blog.getScenes().aliasExists(sceneAlias))) {
			throw(type="GalaxieBlog.Scenes", message="There is no scene called '#sceneAlias#'.");
		}
		transaction {
			entity = loadEntity(arguments.owner);
			entity.setHeroScene(sceneAlias);
			entitySave(entity);
		}
	}

	public boolean function clearOwnMovingHero(required struct owner, required any entity) output="false" hint="Takes the owner's own moving hero off the entity (not saved here; a full-page scene stays). Returns true when there was one." {
		var header = "";
		if (arguments.owner.type eq "pageCollection") {
			if ((arguments.entity.getHeroScene() ?: "") eq getMovingHeroAlias(arguments.owner)) {
				arguments.entity.setHeroScene("");
				return true;
			}
			return false;
		}
		header = arguments.entity.getPostHeader() ?: "";
		variables.blog.posts.clearMovingHeroOnPost(arguments.entity);
		return (arguments.entity.getPostHeader() ?: "") neq header;
	}

	public boolean function applyLastHeroWins(required any entity hint="A Post or PageCollection entity.", required string newKind, string ownerType="post") output="false" hint="Last hero wins (owner, 11-05 and 11-06; the hero pipeline's write side): call on an entity that is getting a new hero, before the caller's own entitySave (inside its transaction). Takes every other hero off it: the picture or video, the map, the carousel, the gradient, the animation and its own moving hero (a collection's plain HeroImageUrl too). Kept: the cover, the video's own cover and captions, a full-page scene on a post, and anything else typed into a post's header. The hero text stays when the new hero shows it (a picture, gradient or animation) and is removed when it can't (a video, map, carousel or moving hero; the Moving hero window starts from it instead). newKind: picture, video, map, carousel, gradient, animation, movingHero, or media (picture or video, by the entity's media). Returns true when anything changed." {
		var p = arguments.entity;
		var owner = getOwner(arguments.ownerType, arguments.ownerType eq "pageCollection" ? p.getPageCollectionId() : p.getPostId());
		var kind = arguments.newKind;
		var media = "";
		var mediaTypeName = "";
		var changed = false;
		if (kind eq "media") {
			kind = "picture";
			media = p.getEnclosureMedia();
			if (not isNull(media) and not isNull(media.getMediaTypeRef())) {
				mediaTypeName = media.getMediaTypeRef().getMediaTypeName() ?: "";
				if (left(mediaTypeName, 5) eq "Video") {
					kind = "video";
				}
			}
		}
		if (not listFind("picture,video,map,carousel,gradient,animation,movingHero", kind)) {
			throw(type="GalaxieBlog.Hero", message="Unknown hero kind: #kind#");
		}
		if (not listFind("picture,video", kind) and not isNull(p.getEnclosureMedia())) {
			p.setEnclosureMedia(javaCast("null",""));
			changed = true;
		}
		// A collection's picture from before its hero was a Media record.
		if (owner.type eq "pageCollection" and kind neq "picture" and len(p.getHeroImageUrl() ?: "")) {
			p.setHeroImageUrl("");
			changed = true;
		}
		if (kind neq "map" and not isNull(p.getEnclosureMap())) {
			p.setEnclosureMap(javaCast("null",""));
			changed = true;
		}
		if (kind neq "carousel" and not isNull(p.getEnclosureCarousel())) {
			p.setEnclosureCarousel(javaCast("null",""));
			changed = true;
		}
		if (kind neq "gradient" and len(p.getHeroGradient() ?: "")) {
			p.setHeroGradient("");
			changed = true;
		}
		if (kind neq "animation" and (len(p.getHeroAnimationEffect() ?: "") or len(p.getHeroAnimationOptions() ?: ""))) {
			p.setHeroAnimationEffect("");
			p.setHeroAnimationOptions("");
			changed = true;
		}
		if (kind neq "movingHero" and clearOwnMovingHero(owner, p)) {
			changed = true;
		}
		if (listFind("video,map,carousel,movingHero", kind) and clearHeroText(p)) {
			changed = true;
		}
		return changed;
	}

	public boolean function clearHeroText(required any entity) output="false" hint="Empties the hero text and its look on a Post or PageCollection entity (not saved here). Returns true when there was any." {
		var p = arguments.entity;
		// Called one by one (not through invoke): ColdFusion and Lucee both make these ORM accessors, but invoke() on them isn't the same on both.
		if (len(p.getHeroOverlayText() ?: "") or len(p.getHeroOverlaySubText() ?: "") or len(p.getHeroOverlayTextColor() ?: "") or len(p.getHeroOverlayFont() ?: "")
			or len(p.getHeroOverlayFontSize() ?: "") or len(p.getHeroOverlayFontSizePhone() ?: "") or len(p.getHeroOverlayShadow() ?: "") or len(p.getHeroOverlayShadowColor() ?: "")
			or len(p.getHeroOverlayGlowColor() ?: "") or len(p.getHeroOverlayGlowOpacity() ?: "") or len(p.getHeroOverlayGlowSoftness() ?: "")) {
			p.setHeroOverlayText("");
			p.setHeroOverlaySubText("");
			p.setHeroOverlayTextColor("");
			p.setHeroOverlayFont("");
			p.setHeroOverlayFontSize("");
			p.setHeroOverlayFontSizePhone("");
			p.setHeroOverlayShadow("");
			p.setHeroOverlayShadowColor("");
			p.setHeroOverlayGlowColor("");
			p.setHeroOverlayGlowOpacity("");
			p.setHeroOverlayGlowSoftness("");
			return true;
		}
		return false;
	}

	public void function flush(required struct owner) output="false" hint="Clears the pages kept on disk that show the owner's hero: the post's, or the collection pages and cards. Never fails the save that calls it." {
		try {
			if (arguments.owner.type eq "pageCollection") {
				variables.blog.flushGalaxieCache("pageCollection");
			} else {
				variables.blog.flushGalaxieCache(type = "post", postId = arguments.owner.id);
			}
		} catch (any cfcatch) {
			// A cache that can't be cleared now is rebuilt when it expires.
		}
	}

	private void function touch(required struct owner, required any entity) output="false" hint="A post's last-changed stamp (Post.Date, sent to search engines). A collection has none." {
		if (arguments.owner.type eq "post") {
			arguments.entity.setDate(variables.blog.blogNow());
		}
	}

	// ************************************************************************************************
	//	The saves. Each one is the same for a post and a collection. The values are checked by the caller (api/Posts.cfc).
	// ************************************************************************************************

	public void function saveHeroText(required struct owner, required struct heroText) output="false" hint="The text over the hero, from the Hero text window (109): heading, subText, colour, font (a font NAME), size and sizePhone (px digits), shadow (none, soft, strong or glow), shadowColour, glowColour, glowOpacity, glowSoftness; and heroStyle only when given. Leaves the hero itself as it is." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			entity.setHeroOverlayText(arguments.heroText.heading);
			entity.setHeroOverlaySubText(arguments.heroText.subText);
			entity.setHeroOverlayTextColor(arguments.heroText.colour);
			entity.setHeroOverlayFont(arguments.heroText.font);
			entity.setHeroOverlayFontSize(arguments.heroText.size);
			entity.setHeroOverlayFontSizePhone(arguments.heroText.sizePhone);
			entity.setHeroOverlayShadow(arguments.heroText.shadow);
			entity.setHeroOverlayShadowColor(arguments.heroText.shadowColour);
			entity.setHeroOverlayGlowColor(arguments.heroText.glowColour);
			entity.setHeroOverlayGlowOpacity(arguments.heroText.glowOpacity);
			entity.setHeroOverlayGlowSoftness(arguments.heroText.glowSoftness);
			if (structKeyExists(arguments.heroText, "heroStyle")) {
				entity.setHeroStyle(arguments.heroText.heroStyle);
			}
			touch(arguments.owner, entity);
			entitySave(entity);
		}
		flush(arguments.owner);
	}

	public void function saveHeroStyle(required struct owner, required string heroStyle) output="false" hint="How the hero shows on the owner's own page: classic, held, band, magazine or parallax, or empty for the blog's choice (Blog Options)." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			entity.setHeroStyle(arguments.heroStyle);
			touch(arguments.owner, entity);
			entitySave(entity);
		}
		flush(arguments.owner);
	}

	public void function saveHeroTextMotion(required struct owner, required string textMotion) output="false" hint="How the hero heading moves in a scene style: slideIn, slideInStay, slideInOut, words, letters or still, or empty to rise and fade as the page scrolls." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			entity.setHeroTextMotion(arguments.textMotion);
			touch(arguments.owner, entity);
			entitySave(entity);
		}
		flush(arguments.owner);
	}

	public void function saveGradient(required struct owner, required string heroGradient, boolean keepHeroText="true", struct heroText=structNew()) output="false" hint="The gradient hero. A gradient takes the place of every other hero (applyLastHeroWins); an empty one only takes the gradient off. The Hero text window owns the text: keepHeroText false (an older caller) sets the heading, color, font and size from heroText { heading, colour, font, size }." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			if (len(trim(arguments.heroGradient))) {
				applyLastHeroWins(entity, "gradient", arguments.owner.type);
			}
			entity.setHeroGradient(arguments.heroGradient);
			if (not arguments.keepHeroText) {
				setOlderHeroText(entity, arguments.heroText);
			}
			entitySave(entity);
		}
		flush(arguments.owner);
	}

	public void function saveAnimation(required struct owner, required string animationEffect, string animationOptions="", boolean keepHeroText="true", struct heroText=structNew()) output="false" hint="The animated hero (an effect name and its JSON options). An animation takes the place of every other hero (applyLastHeroWins); an empty one only takes the animation off. keepHeroText as saveGradient." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			if (len(trim(arguments.animationEffect))) {
				applyLastHeroWins(entity, "animation", arguments.owner.type);
			}
			if (not arguments.keepHeroText) {
				setOlderHeroText(entity, arguments.heroText);
			}
			entity.setHeroAnimationEffect(arguments.animationEffect);
			entity.setHeroAnimationOptions(arguments.animationOptions);
			entitySave(entity);
		}
		flush(arguments.owner);
	}

	private void function setOlderHeroText(required any entity, required struct heroText) output="false" hint="The heading, color, font and size that the gradient and animation windows sent before the Hero text window owned them." {
		arguments.entity.setHeroOverlayText(arguments.heroText.heading ?: "");
		arguments.entity.setHeroOverlayTextColor(arguments.heroText.colour ?: "");
		arguments.entity.setHeroOverlayFont(arguments.heroText.font ?: "");
		arguments.entity.setHeroOverlayFontSize(arguments.heroText.size ?: "");
	}

	public void function saveCover(required struct owner, required string heroCoverImageUrl) output="false" hint="The cover picture (cards and sharing), or none with an empty address. It goes with every kind of hero: nothing else changes." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			entity.setHeroCoverImageUrl(arguments.heroCoverImageUrl);
			entitySave(entity);
		}
		flush(arguments.owner);
	}

	public void function removeHero(required struct owner) output="false" hint="The Hero window's Remove hero: takes whatever hero the owner has off it - picture, video, carousel, map, gradient, animation or its own moving hero. A full-page scene on a post, the cover and the hero text stay. Nothing is deleted from the media library." {
		var entity = "";
		transaction {
			entity = loadEntity(arguments.owner);
			entity.setEnclosureMedia(javaCast("null",""));
			entity.setEnclosureMap(javaCast("null",""));
			entity.setEnclosureCarousel(javaCast("null",""));
			entity.setHeroGradient("");
			entity.setHeroAnimationEffect("");
			entity.setHeroAnimationOptions("");
			if (arguments.owner.type eq "pageCollection") {
				entity.setHeroImageUrl("");
				clearOwnMovingHero(arguments.owner, entity);
			}
			entitySave(entity);
		}
		// A post's own moving hero is in its header, which setPostScene changes on its own.
		if (arguments.owner.type eq "post" and application.blog.getScenes().getPostScene(arguments.owner.id) eq getMovingHeroAlias(arguments.owner)) {
			application.blog.getScenes().setPostScene(arguments.owner.id, "");
		}
		flush(arguments.owner);
	}

	public boolean function saveMovingHeroWins(required struct owner) output="false" hint="After a moving hero is saved: it takes the place of every other hero, and the hero text comes off (the moving hero has its own heading). Returns true when anything came off." {
		var entity = "";
		var changed = false;
		transaction {
			entity = loadEntity(arguments.owner);
			if (applyLastHeroWins(entity, "movingHero", arguments.owner.type)) {
				entitySave(entity);
				changed = true;
			}
		}
		flush(arguments.owner);
		return changed;
	}
}
