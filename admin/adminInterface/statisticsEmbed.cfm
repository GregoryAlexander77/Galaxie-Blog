<!--- One Statistics chart inside another window (2026-12-26, owner: "when i click on most read, i get a chart and then the grid. however,
the other stat related buttons on the front page just open up a grid with no chart. should we make everything consistent", then "yes"):
Traffic Sources shows Where people came from, Most read shows the most read posts, with the same clicks into the details window as
Statistics. Set statsEmbedOnly (sources or posts) and statsEmbedDays (7, 30, 90, 365 or all) and include this. The ids get a prefix
so the Statistics window can be open at the same time. To change the period: $(".statsEmbed").trigger("statsPeriod", [days]). --->
<cfsilent>
<cfparam name="statsEmbedOnly" default="sources">
<cfparam name="statsEmbedDays" default="30">
<cfsavecontent variable="statsEmbedHtml"><cfinclude template="statistics.cfm"></cfsavecontent>
<cfscript>
	statsEmbedIds = {};
	for (statsEmbedMatch in reMatch('id="stats[A-Za-z]+"', statsEmbedHtml)) {
		statsEmbedIds[listGetAt(statsEmbedMatch, 2, '"')] = true;
	}
	if (structCount(statsEmbedIds)) {
		statsEmbedHtml = reReplace(statsEmbedHtml, "\b(" & structKeyList(statsEmbedIds, "|") & ")\b", lCase(statsEmbedOnly) & "\1", "all");
	}
</cfscript>
</cfsilent>
<cfoutput>#statsEmbedHtml#</cfoutput>
