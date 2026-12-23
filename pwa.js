if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('./sw.js').catch(error => {
      console.warn('FC Naters: Service Worker konnte nicht registriert werden.', error);
    });
  });
}
