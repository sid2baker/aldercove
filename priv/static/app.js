const csrf = document.querySelector('meta[name="csrf-token"]').content

const Review = {
  mounted() {
    this.width = 50
    // Keep the picker outside the scrollable row and next to its button.
    this.el.addEventListener("beforetoggle", event => {
      const list = event.target
      if (!list.matches(".field-options") || event.newState !== "open") return
      const box = list.previousElementSibling.getBoundingClientRect()
      const below = innerHeight - box.bottom
      const above = below < 300 && box.top > below
      list.style.left = `clamp(4px, ${box.left}px, 100vw - 17rem - 8px)`
      list.style.top = above ? "auto" : box.bottom + 4 + "px"
      list.style.bottom = above ? innerHeight - box.top + 4 + "px" : "auto"
      list.style.maxHeight = Math.min(360, (above ? box.top : below) - 12) + "px"
    }, true)
    this.el.addEventListener("toggle", event => {
      const list = event.target
      if (!list.matches(".field-options") || event.newState !== "open") return
      list.querySelector('[aria-pressed=true]')?.focus()
    }, true)
    this.el.addEventListener("keydown", event => {
      const list = event.target.closest(".field-options")
      if (!list || !["ArrowDown","ArrowUp"].includes(event.key)) return
      event.preventDefault()
      const options = [...list.querySelectorAll("button:enabled")]
      options[options.indexOf(event.target) + (event.key === "ArrowDown" ? 1 : -1)]?.focus()
    })
    this.el.addEventListener("pointerdown", event => {
      this.touch = event.pointerType === "touch"
      const bar = event.target
      if (bar.id !== "scan-divider" || event.button !== 0) return
      const frame = this.el.getBoundingClientRect()
      bar.setPointerCapture(event.pointerId)
      bar.onpointermove = e => this.resize(100 * (e.clientX - frame.left) / frame.width)
      bar.onlostpointercapture = () => { bar.onpointermove = null }
    })
    this.el.addEventListener("click", event => {
      const reading = event.target.closest("#items .reading")
      if (!reading || reading.disabled) return
      reading.focus({preventScroll:true})
      // Native keyboard activation has detail 0. A mouse click just highlights.
      if (event.detail === 0 || event.detail === 2 || this.touch) {
        this.pushEvent("edit_result", {item:reading.closest("li").dataset.index, column:reading.dataset.column})
      }
    })
    this.turnPage = event => {
      if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey ||
          event.target.closest("input,textarea,select,.field-options,[contenteditable]")) return
      const step = {ArrowLeft:-1, ArrowRight:1}[event.key]
      if (!step) return
      if (event.target.id === "scan-divider") {
        event.preventDefault()
        return this.resize(this.width + 5 * step)
      }
      const next = Number(this.el.dataset.page) + step
      const button = this.el.querySelector('.pager button[phx-value-number="' + next + '"]:enabled')
      if (button) {
        event.preventDefault()
        button.click()
      }
    }
    window.addEventListener("keydown", this.turnPage)
    this.el.addEventListener("focusin", () => this.highlight())
    this.el.addEventListener("focusout", () => this.clear())
  },
  destroyed() { window.removeEventListener("keydown", this.turnPage) },
  updated() {
    this.resize(this.width)
    this.highlight()
  },
  resize(width) {
    this.width = Math.max(20, Math.min(80, Math.round(width)))
    this.el.style.setProperty("--paper-width", this.width + "%")
    this.el.querySelector("#scan-divider")?.setAttribute("aria-valuenow", this.width)
  },
  clear() {
    this.el.querySelector("rect.active")?.classList.remove("active")
  },
  highlight() {
    this.clear()
    const field = document.activeElement
    if (!field?.matches("#items .reading[data-page]")) return
    if (field.dataset.page !== this.el.dataset.page) {
      if (this.el.querySelector("#preview-" + field.dataset.page)) this.pushEvent("activate", {number: field.dataset.page})
      return
    }
    const row = field.closest("li")
    if (row.dataset.crop && row.dataset.crop !== this.el.dataset.crop) {
      this.pushEvent("focus_crop", {index:row.dataset.index})
      return
    }
    const box = this.el.querySelector('rect[data-item="' + field.id + '"]')
    if (!box) return
    box.classList.add("active")
    const sheet = this.el.querySelector(".sheet")
    const frame = sheet.getBoundingClientRect()
    const bounds = box.getBoundingClientRect()
    const top = sheet.querySelector(".pager")?.getBoundingClientRect().bottom ?? frame.top
    if (bounds.top < top || bounds.bottom > frame.bottom) {
      sheet.scrollTop += bounds.top - frame.top - (frame.height - bounds.height) / 2
    }
  }
}

function cropBounds(paper) {
  const box = paper.querySelector(".crop-outline")
  const [x,y,w,h] = ["x","y","width","height"].map(k => Number(box.getAttribute(k)))
  return {left:x, top:y, right:x+w, bottom:y+h}
}

function placeCrop(frame, {left,top,right,bottom}) {
  frame.style.inset = [top,1-right,1-bottom,left].map(n => n*100+"%").join(" ")
}

function dragCrop(event, canvas, commit) {
  const handle = event.target
  const edge = handle.dataset.edge
  if (!edge || !event.isPrimary || event.button !== 0) return
  const frame = handle.parentElement
  const original = frame.style.inset
  const {left,top,right,bottom} = cropBounds(canvas.parentElement)
  const {width,height} = canvas.getBoundingClientRect()
  const clamp = (n,min,max) => Math.max(min, Math.min(n,max))
  handle.setPointerCapture(event.pointerId)
  let rect
  handle.onpointermove = e => {
    const dx = (e.clientX-event.clientX)/width, dy = (e.clientY-event.clientY)/height
    rect = {left,top,right,bottom}
    if (edge === "move") {
      const x = clamp(dx,-left,1-right), y = clamp(dy,-top,1-bottom)
      rect = {left:left+x,top:top+y,right:right+x,bottom:bottom+y}
    } else {
      if (edge.includes("w")) rect.left = clamp(left+dx,0,right-8/width)
      if (edge.includes("e")) rect.right = clamp(right+dx,left+8/width,1)
      if (edge.includes("n")) rect.top = clamp(top+dy,0,bottom-8/height)
      if (edge.includes("s")) rect.bottom = clamp(bottom+dy,top+8/height,1)
    }
    frame.classList.add("dragging")
    placeCrop(frame, rect)
  }
  handle.onpointerup = () => {
    if (rect) commit(rect)
  }
  handle.onlostpointercapture = () => {
    frame.style.inset = original
    frame.classList.remove("dragging")
    handle.onpointermove = handle.onpointerup = handle.onlostpointercapture = null
  }
}

const EditorDialog = {
  mounted() {
    this.el.oncancel = event => {
      event.preventDefault()
      this.pushEvent(this.el.dataset.cancel, {})
    }
    this.el.addEventListener("keydown", event => {
      if (event.key === "Escape") this.el.oncancel(event)
    })
    if (this.el.id === "result-editor") {
      const fillReading = text => {
        const input = this.el.querySelector("#reading-text")
        input.value = text
        input.focus()
      }
      this.handleEvent("reading_updated", ({text}) => fillReading(text))
      this.el.onclick = event => {
        const choice = event.target.closest(".ocr-choice")
        if (choice) fillReading(choice.value)
      }
    }
    this.el.showModal()
  },
  destroyed() {
    this.el.close()
    document.querySelector(this.el.dataset.return)?.focus({preventScroll:true})
  }
}

function placeLineButton(button, value, view) {
  if (button.getAttribute("phx-value-axis") === "rows") {
    button.style.top = (value-view.y)*100/view.height + "%"
  } else {
    button.style.left = (value-view.x)*100/view.width + "%"
  }
}

const Paper = {
  updated() {
    for (const button of this.el.querySelectorAll(".remove-line")) {
      placeLineButton(button, Number(button.getAttribute("phx-value-position")), this.el.querySelector("svg").viewBox.baseVal)
    }
    const frame = this.el.querySelector(".crop-frame")
    if (frame && !frame.classList.contains("dragging")) placeCrop(frame, cropBounds(this.el))
  },
  async mounted() {
    this.request = new AbortController()
    const {id, page: number} = this.el.dataset
    const page = Number(number)
    const canvas = this.el.querySelector("canvas")
    const context = canvas.getContext("2d")
    let start
    const point = event => {
      const box = canvas.getBoundingClientRect()
      const unit = n => Math.max(0, Math.min(1, n))
      return [unit((event.clientX - box.left) / box.width), unit((event.clientY - box.top) / box.height)]
    }
    const draw = ([x,y],[u,v]) => {
      const {width:w, height:h} = canvas
      const left = Math.min(x,u), top = Math.min(y,v)
      const right = Math.max(x,u), bottom = Math.max(y,v)
      context.drawImage(this.bitmap,0,0)
      context.fillStyle = "rgba(10,135,112,.16)"
      context.strokeStyle = "#007560"
      context.lineWidth = 2 * w / canvas.clientWidth
      const area = [left*w, top*h, (right-left)*w, (bottom-top)*h]
      context.fillRect(...area)
      context.strokeRect(...area)
      return {left,top,right,bottom}
    }
    const busy = () => this.el.dataset.optimizing === "true" || this.el.closest("#review").dataset.busy === "true"
    const adjust = rect => {
      if (!busy()) this.pushEvent("adjust_crop", {id,page,rect})
    }
    try {
      const response = await fetch(this.el.dataset.url, {signal:this.request.signal,cache:"no-store"})
      if (!response.ok) throw new Error()
      this.bitmap = await createImageBitmap(await response.blob())
      if (this.request.signal.aborted) return this.bitmap.close()
      canvas.width = this.bitmap.width
      canvas.height = this.bitmap.height
      context.drawImage(this.bitmap,0,0)
      this.pushEvent("loaded", {id,page,revision:Number(this.el.dataset.revision),
        aspect:Number(response.headers.get("x-page-aspect")),count:Number(response.headers.get("x-page-count"))})
    } catch {
      if (!this.request.signal.aborted) this.pushEvent("unavailable",{id,page})
      return
    }
    this.updated()
    this.el.onpointerdown = event => {
      if (!busy()) dragCrop(event, canvas, adjust)
    }
    const revision = Number(this.el.dataset.revision)
    const separators = () => [...this.el.querySelectorAll("line.separator")]
    const axes = {rows:"y", columns:"x"}
    const position = line => Number(line.getAttribute(axes[line.dataset.axis]+"1"))
    // SVG uses page coordinates, even when the bitmap contains only the crop.
    const coordinate = (axis,e) => {
      const {x,y,width,height} = this.el.querySelector("svg").viewBox.baseVal
      const [u,v] = point(e)
      return axis === "rows" ? y + v*height : x + u*width
    }
    const move = (line,value) => {
      const attr = axes[line.dataset.axis]
      line.setAttribute(attr+"1", value)
      line.setAttribute(attr+"2", value)
      if (edit?.button) placeLineButton(edit.button, value, this.el.querySelector("svg").viewBox.baseVal)
    }
    let edit
    const insideCrop = e => {
      const crop = this.el.querySelector(".crop-outline")?.getBoundingClientRect()
      return !crop || (e.clientX > crop.left && e.clientX < crop.right &&
                       e.clientY > crop.top && e.clientY < crop.bottom)
    }
    const highlight = (line, state = "active") => {
      this.el.querySelector("line.active, line.removing")?.classList.remove("active","removing")
      line?.classList.add(state)
      canvas.style.cursor = !line ? "" : line.dataset.axis === "rows" ? "row-resize" : "col-resize"
    }
    const nearestLine = e => {
      let nearest, distance = e.pointerType === "touch" ? 12 : 8
      const {x,y,width,height} = this.el.querySelector("svg").viewBox.baseVal
      const [u,v] = point(e)
      const scale = {rows:canvas.clientHeight/height, columns:canvas.clientWidth/width}
      const at = {rows:y+v*height, columns:x+u*width}
      for (const line of separators()) {
        const axis = line.dataset.axis
        const delta = Math.abs(position(line)-at[axis])*scale[axis]
        if (delta < distance) { nearest=line; distance=delta }
      }
      return nearest
    }
    if (this.el.dataset.tool !== "read") {
      this.el.onpointerover = e => {
        if (!e.target.matches(".remove-line")) return
        const axis = e.target.getAttribute("phx-value-axis")
        const value = Number(e.target.getAttribute("phx-value-position"))
        highlight(separators().find(l => l.dataset.axis === axis && position(l) === value), "removing")
      }
      this.el.onpointerout = () => { if (!edit) highlight(null) }
    }
    const beginEdit = e => {
      if (!insideCrop(e)) return
      const line = nearestLine(e)
      const axis = line?.dataset.axis || this.el.dataset.tool
      highlight(line)
      const button = line && this.el.querySelector(`.remove-line[phx-value-axis="${axis}"][phx-value-position="${line.getAttribute(axes[axis]+"1")}"]`)
      edit = {axis,line,button,original:line && position(line),start:coordinate(axis,e)}
    }
    const finishEdit = e => {
      const {line,axis,original,start} = edit
      if (line) move(line,original)
      edit = null
      highlight(null)
      if (!insideCrop(e)) return
      const value = coordinate(axis,e) + (line ? original-start : 0)
      if (value <= 0 || value >= 1 || value === original) return
      const lines = {rows:[],columns:[]}
      for (const item of separators()) {
        if (item !== line) lines[item.dataset.axis].push(position(item))
      }
      lines[axis].push(value)
      lines[axis].sort((a,b)=>a-b)
      this.pushEvent("layout_lines",{id,page,revision,lines})
    }
    canvas.onpointerdown = e => {
      if (!e.isPrimary || e.button !== 0 || busy() || this.el.dataset.stage === "image") return
      canvas.setPointerCapture(e.pointerId)
      if (this.el.dataset.tool !== "read") return beginEdit(e)
      start = point(e)
    }
    canvas.onpointermove = e => {
      if (!e.isPrimary) return
      if (edit?.line) move(edit.line,edit.original + (coordinate(edit.axis,e)-edit.start))
      if (!edit && this.el.dataset.tool !== "read") highlight(nearestLine(e))
      if (start && e.isPrimary && this.el.dataset.stage === "crop") draw(start,point(e))
    }
    canvas.onpointercancel = () => {
      if (edit?.line) move(edit.line,edit.original)
      highlight(null)
      edit = start = null
      context.drawImage(this.bitmap,0,0)
    }
    canvas.onpointerup = e => {
      if (edit && e.isPrimary) return finishEdit(e)
      if (!start || !e.isPrimary) return
      const rect = draw(start, point(e))
      start = null
      context.drawImage(this.bitmap,0,0)
      const width = rect.right - rect.left
      const height = rect.bottom - rect.top
      if (this.el.dataset.stage === "crop" && width*canvas.width >= 6 && height*canvas.height >= 6) return adjust(rect)
      if (width*canvas.clientWidth > 4 || height*canvas.clientHeight > 4) return

      // Hit-test clicks only, so a new selection can start inside a highlight.
      for (const box of this.el.querySelectorAll("rect[data-item]")) {
        const {left, top, right, bottom} = box.getBoundingClientRect()
        if (e.clientX >= left && e.clientX <= right && e.clientY >= top && e.clientY <= bottom) {
          document.getElementById(box.dataset.item)?.focus()
          break
        }
      }
    }
  },
  destroyed() {
    this.request.abort()
    this.bitmap?.close()
  }
}

const Snippets = {
  mounted() {
    this.paste = event => {
      const images = Array.from(event.clipboardData.files).filter(f => ["image/png","image/jpeg"].includes(f.type))
      if (!images.length || this.el.querySelector("input[type=file]").disabled) return
      event.preventDefault()
      this.upload("images", images)
    }
    document.addEventListener("paste", this.paste)
  },
  destroyed() { document.removeEventListener("paste", this.paste) }
}

const Patient = {
  mounted() {
    const {name, birth, confirmed} = this.el.elements
    const file = this.el.querySelector("input[type=file]")
    const error = this.el.querySelector("small")
    this.el.addEventListener("input", event => {
      if (event.target !== confirmed) confirmed.checked = false
    })
    file.onchange = async () => {
      const selected = file.files[0]
      name.value = birth.value = ""
      error.hidden = false
      if (!selected || selected.size > 4096) return
      const lines = (await selected.text()).trim().split(/\r?\n|\t/)
      if (file.files[0] !== selected || lines.length !== 2 || !lines[0].trim() || lines[0].length > 200) return
      birth.value = lines[1].trim().replace(/^(\d\d)\.(\d\d)\.(\d{4})$/, "$3-$2-$1")
      if (!birth.value) return
      name.value = lines[0].trim()
      error.hidden = true
    }
  }
}

const PrintDraft = {
  mounted() { this.el.querySelector("#print-draft").onclick = () => window.print() }
}

new LiveView.LiveSocket("/live", Phoenix.Socket, {params: {_csrf_token: csrf}, hooks: {Paper, EditorDialog, Review, Snippets, Patient, PrintDraft}}).connect()
