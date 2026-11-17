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

SEXP_FILE         := $(PROJECT_NAME).sexp

##----------------------------------------------------------------------
## Testing

.PHONY: test.byte test.opt

test.byte: byte
	PMP6_CONFIG_FILE=$(SEXP_FILE) dune exec server/main.bc

test.opt: opt
	PMP6_CONFIG_FILE=$(SEXP_FILE) dune exec server/main.exe

##----------------------------------------------------------------------
## Installing

.PHONY: install install-unit install.byte install.opt install.static install.etc

install-unit:
	cp pmp6-site.service /etc/systemd/system

install: install.opt

install.byte: byte install.etc install.static | $(PREFIX)bin $(addprefix $(PREFIX),$(DATADIR) $(LOGDIR))
	install -m 755 _build/default/server/main.bc $(PREFIX)bin/$(PROJECT_NAME)

install.opt: opt install.etc install.static | $(PREFIX)bin $(addprefix $(PREFIX),$(DATADIR) $(LOGDIR))
	install -m 755 _build/default/server/main.exe $(PREFIX)bin/$(PROJECT_NAME)

install.static: | $(PREFIX)$(STATICFILESDIR) $(PREFIX)$(ELIOMSTATICDIR)
	cp -r $(LOCAL_STATIC)/* $(PREFIX)$(STATICFILESDIR)
	[ -z $(WWWUSER) ] || chown -R $(WWWUSER):$(WWWGROUP) $(PREFIX)$(STATICFILESDIR)
	install $(addprefix -o ,$(WWWUSER)) $(addprefix -g ,$(WWWGROUP)) _build/default/client/$(PROJECT_NAME).js $(PREFIX)$(ELIOMSTATICDIR)

install.etc: $(SEXP_FILE) | $(PREFIX)$(ETCDIR)
	install -t $(PREFIX)$(ETCDIR) $^

$(addprefix $(PREFIX),$(ETCDIR) bin):
	install -d $@

$(addprefix $(PREFIX),$(DATADIR) $(LOGDIR) $(STATICFILESDIR) $(ELIOMSTATICDIR)):
	install $(addprefix -o ,$(WWWUSER)) $(addprefix -g ,$(WWWGROUP)) -d $@

##----------------------------------------------------------------------
## Compilation

byte:
	dune build @byte

opt:
	dune build @opt

##----------------------------------------------------------------------
## Management CLI

include Makefile.manage

##----------------------------------------------------------------------
## Clean up

.PHONY: clean

clean:
	dune clean
	-rm -rf local

##----------------------------------------------------------------------
## Format

fmt:
	dune fmt
