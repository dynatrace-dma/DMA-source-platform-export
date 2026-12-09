-- Pandoc filter for build-docs.sh: point relative links at the rendered pages.
-- A link such as "walkthrough.md#9-publish" becomes "walkthrough.html#9-publish".
-- Absolute links (http, https, mailto) are left alone.

function Link(el)
  local t = el.target
  if t:match("^%a[%w+.-]*:") then
    return el
  end
  local path, frag = t:match("^([^#]+)%.md(#?.*)$")
  if path then
    el.target = path:gsub("^%./", "") .. ".html" .. frag
  end
  return el
end
