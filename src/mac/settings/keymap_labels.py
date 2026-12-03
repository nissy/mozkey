"""Compile the shared command translations into a native property list."""
import plistlib
import sys
import xml.etree.ElementTree as ET

if __name__ == '__main__':
  messages = ET.parse(sys.argv[1]).iter('message')
  labels = {m.findtext('source'): m.findtext('translation') for m in messages
            if m.findtext('source') and m.findtext('translation')}
  with open(sys.argv[2], 'wb') as output:
    plistlib.dump(labels, output)
