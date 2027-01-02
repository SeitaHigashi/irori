.pragma library
// file:// URL of an absolute path: escapes what would end or change it (# ? % space), and a path without a
// leading slash (C:/...) gets the one a URL needs. "" stays "".
function url(path) {
  return path && "file://" + (path.startsWith("/") ? "" : "/") + encodeURI(path).replace(/[?#]/g, encodeURIComponent);
}
