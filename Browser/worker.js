// One native channel per tab. Never send tab URLs, cookies, or page content.
chrome.runtime.onConnect.addListener(tab => {
  const sites = {"https://music.youtube.com":"youtube", "https://music.163.com":"cloud"};
  const site = sites[tab.sender?.origin];
  if (!site || tab.sender.frameId !== 0) return tab.disconnect();
  const host = chrome.runtime.connectNative("app.lyriccanvas.player");
  tab.onMessage.addListener(state => host.postMessage({...state, site}));
  host.onMessage.addListener(command => tab.postMessage(command));
  tab.onDisconnect.addListener(() => host.disconnect());
  host.onDisconnect.addListener(() => {
    void chrome.runtime.lastError;
    tab.disconnect();
  });
});
