pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Windows as Win

// Windows version of services/Secrets.qml: the Credential Manager instead of the Secret Service.
Singleton {
  function read(service, done) { done(Win.Credentials.read(service)); }
  function save(service, label, value, done) { done(Win.Credentials.write(service, value)); }
  function clear(service, done) { Win.Credentials.remove(service); done(); }
}
