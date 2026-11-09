##----------------------------------------------------------------------
## DISCLAIMER
##
## This file contains the rules to make an Eliom project. The project is
## configured through the variables in the file Makefile.options.
##----------------------------------------------------------------------

##----------------------------------------------------------------------
## General

.PHONY: all byte opt

all: byte opt

DIST_DIRS          := $(ETCDIR) $(DATADIR) $(LOGDIR) \
		      $(STATICFILESDIR) $(ELIOMSTATICDIR)

SEXP_IN           := $(PROJECT_NAME).sexp
SEXP_FILE         := $(TEST_PREFIX)$(ETCDIR)/$(PROJECT_NAME).sexp

##----------------------------------------------------------------------
## Testing

.PHONY: test.byte test.opt

test.byte: byte | $(addprefix $(TEST_PREFIX),$(DIST_DIRS))
	PMP6_CONFIG_FILE=$(SEXP_FILE) dune exec server/main.bc

test.opt: opt | $(addprefix $(TEST_PREFIX),$(DIST_DIRS))
	PMP6_CONFIG_FILE=$(SEXP_FILE) dune exec server/main.exe

$(addprefix $(TEST_PREFIX), $(DIST_DIRS)):
	mkdir -p $@

##----------------------------------------------------------------------
## Installing & Running

.PHONY: install install.byte install.opt install.static install.etc install.bin install.bin.byte install.bin.opt run.byte run.opt

install-unit:
	cp pmp6-site.service /etc/systemd/system

install: install.opt

install.byte: byte install.bin.byte install.etc install.static | $(addprefix $(PREFIX),$(DATADIR) $(LOGDIR))

install.opt: opt install.bin.opt install.etc install.static | $(addprefix $(PREFIX),$(DATADIR) $(LOGDIR))

install.bin: install.bin.opt

install.bin.byte: byte | $(PREFIX)bin
	install -m 755 _build/default/server/main.bc $(PREFIX)bin/$(PROJECT_NAME)

install.bin.opt: opt | $(PREFIX)bin
	install -m 755 _build/default/server/main.exe $(PREFIX)bin/$(PROJECT_NAME)

install.static: | $(PREFIX)$(STATICFILESDIR) $(PREFIX)$(ELIOMSTATICDIR)
	cp -r $(LOCAL_STATIC)/* $(PREFIX)$(STATICFILESDIR)
	[ -z $(WWWUSER) ] || chown -R $(WWWUSER):$(WWWGROUP) $(PREFIX)$(STATICFILESDIR)
	install $(addprefix -o ,$(WWWUSER)) $(addprefix -g ,$(WWWGROUP)) _build/default/client/$(PROJECT_NAME).js $(PREFIX)$(ELIOMSTATICDIR)

install.etc: $(SEXP_FILE) | $(PREFIX)$(ETCDIR)
	install -t $(PREFIX)$(ETCDIR) $^

.PHONY: print-install-files
print-install-files:
	@echo $(PREFIX)bin/$(PROJECT_NAME)
	@echo $(PREFIX)$(STATICFILESDIR)
	@echo $(PREFIX)$(ELIOMSTATICDIR)
	@echo $(PREFIX)$(ETCDIR)

$(addprefix $(PREFIX),$(ETCDIR) bin):
	install -d $@

$(addprefix $(PREFIX),$(DATADIR) $(LOGDIR) $(STATICFILESDIR) $(ELIOMSTATICDIR)):
	install $(addprefix -o ,$(WWWUSER)) $(addprefix -g ,$(WWWGROUP)) -d $@

run.byte:
	PMP6_CONFIG_FILE=${PREFIX}${ETCDIR}/${PROJECT_NAME}.sexp dune exec server/main.bc

run.opt:
	PMP6_CONFIG_FILE=${PREFIX}${ETCDIR}/${PROJECT_NAME}.sexp dune exec server/main.exe

##----------------------------------------------------------------------
## Config files

$(SEXP_FILE): $(SEXP_IN) | $(TEST_PREFIX)$(ETCDIR)
	install $< $@

##----------------------------------------------------------------------
## Compilation

byte: $(SEXP_FILE) | $(TEST_PREFIX)$(ELIOMSTATICDIR)
	dune build @byte
	cp -f _build/default/client/$(PROJECT_NAME).js $(TEST_PREFIX)$(ELIOMSTATICDIR)/$(PROJECT_NAME).js

opt: $(SEXP_FILE) | $(TEST_PREFIX)$(ELIOMSTATICDIR)
	dune build @opt
	cp -f _build/default/client/$(PROJECT_NAME).js $(TEST_PREFIX)$(ELIOMSTATICDIR)/$(PROJECT_NAME).js

##----------------------------------------------------------------------
## Management CLI

include Makefile.manage

##----------------------------------------------------------------------
## Clean up

.PHONY: clean

clean:
	dune clean
	-rm -f $(TEST_PREFIX)$(ELIOMSTATICDIR)/$(PROJECT_NAME).js
distclean: clean
	-rm -rf $(TEST_PREFIX)

##----------------------------------------------------------------------
## Format

fmt:
	dune fmt
