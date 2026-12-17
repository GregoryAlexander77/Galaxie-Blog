							<cfsilent><!--- 
							Needed arguments: 
							pageId: using the pageId found in the root index.cfm template
							menuDivName: either topMenu or fixedNavMenu
							session.isMobile (true/false)
							This menu is used on two different div's, and each div has a different menu script for mobile and desktop. The topMenu is invoked when the page initially loads and is at the top of the page underneath the title, and the fixedNavMenu is fixed to the very top of the page when the user scrolls down the page. The menu's should be identical but there are two different scripts.
							We need to set a numeric value to determine what div is calling the toggleSideBarPanel javascript menu as our "javascript:toggleSideBarPanel('menuDivName'); statement is failing with a single qouted string. Send 1 for topMenu, and 2 for the fixedNavMenu.
							--->
							<cfscript>
								if (menuDivName eq 'topMenu') {
									layerNumber = 1;
								} else if (menuDivName eq 'fixedNavMenu') {
									layerNumber = 2;
								} else {
									// Used in the admin interface when previewing output
									layerNumber = 3;
								}
								// Don't defer the script when in preview mode
								if (menuDivName eq 'topMenuPreview') {
									scriptTypeString = "text/javascript";
								}
								// Get the parent categories
								parentCategories = application.blog.categories.getCategories(parentCategory=1);
								// Get the themes. This is a HQL array
								themeNames = application.blog.themes.getThemeNames();
							</cfscript>
							<!--- Note: do not cache this template. There would be no gain due to the number of conditional blocks requred.--->
							</cfsilent>
							<nav>
								<!--- Include the navigation menu content template. Note: the Kendo menu should not be lazy loaded and needs to be loaded immediately. --->
								<cfinclude template="navigationMenu.cfm">
								<script type="text/javascript">
									$(document).ready(function() {	
										$("#<cfoutput>#menuDivName#</cfoutput>").kendoMenu();
									});//..document.ready
									<!--- A desktop menu that wraps (a narrow window or a tablet, 2026-10-22, owner): Categories and the collections menu
									become the phone's one combined dropdown, and the admin icon goes when the member Sign in is there. Tried again
									whenever the window changes size, so the full menu comes back when there is room. Defined once for both menus. --->
									if (!window.galaxieCompactMenus) {
										window.galaxieCompactMenus = function() {
											function wraps(menu) {
												var items = menu.children("li:visible");
												if (items.length < 2) { return false; }
												var top = items.first()[0].getBoundingClientRect().top;
												var wrapped = false;
												items.each(function() { if (this.getBoundingClientRect().top > top + 5) { wrapped = true; } });
												return wrapped;
											}
											<!--- Still too wide beside a wide logo, such as the Site Wizard's name logo (2026-10-25, owner): the logo stops
											spanning both rows of the desktop header, so the menu row runs the full width under it rather than one icon
											wrapping. Only the header under the title; the bar fixed to the top when scrolling has no logo row. --->
											function menuBelowLogo(below) {
												var logo = document.getElementById("logo"), holder = document.getElementById("topMenuContainer");
												<!--- Computer header only (2026-12-05): the phone header always has the menu under the logo. Running this there
												moved the phone menu beside the logo when the page loaded and back again 1.5 seconds later, which made the
												page jump (most of the phones' layout shift in Lighthouse). The computer header's logo cell is marked. --->
												if (!logo || !holder || logo.parentNode === holder.parentNode || !logo.hasAttribute("data-spans-menu")) { return; }
												logo.rowSpan = below ? 1 : 2;
												holder.colSpan = below ? 2 : 1;
											}
											<!--- The follow icons at the right side of the header (topMenuHtml.cfm, 2026-12-16): level with the menu, or with
											the blog's name above it when the menu needs the room (2026-12-17), or not shown when neither row has room. The scrolling bar is measured while it is still hidden;
											its icons show once its menu does, which is at the first scroll (tailEndScripts.cfm). --->
											function placeFollow(menu, list, name) {
												if (!menu.length || !list.length) { return; }
												var bar = document.getElementById("fixedNavHeader"), inBar = list.parent()[0] === bar, kept = null;
												if (inBar && getComputedStyle(bar).display === "none") { kept = bar.style.cssText; bar.style.display = "block"; bar.style.opacity = "0"; }
												var items = menu.children("li:visible"), holder = list.parent()[0].getBoundingClientRect(), icons = list[0].getBoundingClientRect();
												if (items.length) {
													var row = items[0].getBoundingClientRect(), right = 0;
													items.each(function() { right = Math.max(right, this.getBoundingClientRect().right); });
													var top = row.top + row.height / 2 - icons.height / 2;
													if (right + 10 > icons.left && name) {
														var text = document.createRange(), cell = name.getBoundingClientRect(), words;
														text.selectNodeContents(name);
														words = text.getBoundingClientRect();
														right = words.width ? words.right : cell.left;
														if (!words.width) { words = cell; }
														top = Math.max(cell.top + 4, Math.min(words.top + words.height / 2 - icons.height / 2, row.top - icons.height - 2));
													}
													list.css({ top: (top - holder.top) + "px", visibility: right + 10 <= icons.left && menu.css("visibility") === "visible" ? "visible" : "hidden" });
												}
												if (kept !== null) { bar.style.cssText = kept; }
											}
											$("#topMenu, #fixedNavMenu").each(function() {
												var menu = $(this), isTop = this.id === "topMenu";
												menu.find("> li.galaxieMenuSplit, > li.galaxieAdminMenuItem").show();
												menu.find("> li.galaxieMenuCombined").hide();
												if (isTop) { menuBelowLogo(false); }
												if (!wraps(menu)) { return; }
												if (menu.find("> li.galaxieMenuCombined").length) {
													menu.find("> li.galaxieMenuSplit").hide();
													menu.find("> li.galaxieMenuCombined").show();
												}
												if (menu.find("> li.galaxieMemberMenuItem").length) {
													menu.find("> li.galaxieAdminMenuItem").hide();
												}
												if (isTop && wraps(menu)) { menuBelowLogo(true); }
											});
											placeFollow($("#topMenu"), $(".galaxieHeaderEnd > .galaxieHeaderFollow"), document.getElementById("blogNameContainer"));
											placeFollow($("#fixedNavMenu"), $("#fixedNavHeader > .galaxieHeaderFollow"));
										};
										var galaxieCompactTimer = null;
										$(document).on("scroll.galaxieFollow", function() {
											if ($(document).scrollTop() > 40) { $(document).off("scroll.galaxieFollow"); setTimeout(galaxieCompactMenus, 0); }
										});
										$(window).on("load", function() { galaxieCompactMenus(); setTimeout(galaxieCompactMenus, 1500); });
										$(window).on("resize", function() { clearTimeout(galaxieCompactTimer); galaxieCompactTimer = setTimeout(galaxieCompactMenus, 250); });
									}
								</script>
							<cfif session.isMobile or menuDivName eq 'fixedNavMenu'>				
								<style>
								  .k-sprite {
									text-indent: 0;
									font-size: .75em;
								  }
								</style>
							</cfif>
							</nav>