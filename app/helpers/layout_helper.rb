# frozen_string_literal: true

module LayoutHelper
  def sidebar_link(title, path, icon_path, options = {})
    is_active = current_page?(path)

    link_classes = [
      "group flex items-center pl-8 pr-2 py-2 text-sm font-medium rounded-md",
      is_active ? "bg-gray-900 text-white" : "text-gray-300 hover:bg-gray-700 hover:text-white"
    ].join(" ")

    icon_classes = [
      "mr-3 h-4 w-4",
      is_active ? "text-gray-300" : "text-gray-400 group-hover:text-gray-300"
    ].join(" ")

    link_to path, class: link_classes, **options do
      content_tag(:svg, class: icon_classes, fill: "none", viewBox: "0 0 24 24", stroke: "currentColor") do
        content_tag(:path, nil, "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-width": "2", d: icon_path)
      end + title
    end
  end

  def breadcrumb_item(title, path = nil, is_current: false)
    content_for :breadcrumbs do
      content_tag(:li) do
        content_tag(:div, class: "flex items-center") do
          chevron = content_tag(:svg, class: "w-5 h-5 text-gray-400", fill: "currentColor", viewBox: "0 0 20 20") do
            content_tag(:path, nil, "fill-rule": "evenodd", d: "M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z", "clip-rule": "evenodd")
          end

          if is_current || path.nil?
            text = content_tag(:span, title, class: "ml-1 text-sm font-medium text-gray-500 md:ml-2")
          else
            text = link_to(title, path, class: "ml-1 text-sm font-medium text-gray-500 hover:text-gray-700 md:ml-2")
          end

          chevron + text
        end
      end
    end
  end
end
