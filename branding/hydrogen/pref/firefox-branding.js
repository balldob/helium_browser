/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at http://mozilla.org/MPL/2.0/. */

// Hydrogen's default preferences. These are built into the browser; users can
// still change any of them in Settings or about:config.

// ----- Start page & first run -----
pref("startup.homepage_override_url", "");
pref("startup.homepage_welcome_url", "");
pref("startup.homepage_welcome_url.additional", "");
pref("browser.startup.page", 3);                 // restore the previous session
pref("hydrogen.newtab.enabled", true);           // Hydrogen start page for about:home / about:newtab
pref("browser.startup.homepage.abouthome_cache.enabled", false);
pref("browser.aboutwelcome.enabled", false);
pref("browser.shell.checkDefaultBrowser", false);
pref("browser.aboutConfig.showWarning", false);

// ----- Look -----
pref("extensions.activeThemeID", "firefox-compact-dark@mozilla.org");
pref("browser.toolbars.bookmarks.visibility", "always");
pref("browser.compactmode.show", true);
pref("browser.tabs.hoverPreview.enabled", true);
pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

// ----- Privacy -----
pref("privacy.globalprivacycontrol.enabled", true);
pref("privacy.donottrackheader.enabled", true);
pref("network.prefetch-next", false);
pref("network.predictor.enabled", false);
pref("browser.urlbar.speculativeConnect.enabled", false);
pref("browser.newtabpage.activity-stream.showSponsored", false);
pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);
pref("browser.urlbar.suggest.quicksuggest.sponsored", false);
pref("browser.urlbar.suggest.quicksuggest.nonsponsored", false);
pref("browser.discovery.enabled", false);
pref("app.shield.optoutstudies.enabled", false);
pref("datareporting.healthreport.uploadEnabled", false);
pref("datareporting.policy.dataSubmissionEnabled", false);
pref("toolkit.telemetry.enabled", false);
pref("toolkit.telemetry.unified", false);
pref("browser.ping-centre.telemetry", false);

// ----- Updates -----
// Hydrogen is built from source, so Mozilla's updates would replace it with
// Firefox. Update by rebuilding Hydrogen on a newer Firefox version.
pref("app.update.enabled", false);
pref("app.update.auto", false);
pref("app.update.url.manual", "https://github.com/balldob/hydrogen_browser");
pref("app.update.url.details", "https://github.com/balldob/hydrogen_browser");

// Number of usages of the web console.
// If this is less than 5, then pasting code into the web console is disabled
pref("devtools.selfxss.count", 5);
